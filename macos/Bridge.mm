#import "Bridge.h"
#import <IOBluetooth/IOBluetooth.h>
#import <CoreBluetooth/CoreBluetooth.h>
#include "../src/bluetooth.hpp"
#include <algorithm>

// Only touch IOBluetooth on the main run loop. The Sony session consumes a
// bounded mailbox on a serial worker and never waits on the UI for a reply.
@interface XMLink : NSObject <IOBluetoothRFCOMMChannelDelegate> {
@public
    NSCondition *lock;
    NSMutableData *inbox;
    NSString *failure;
    NSString *stage;
    void (^input)(void);
    bool opened, stopped;
    IOBluetoothDevice *device;
    IOBluetoothRFCOMMChannel *channel;
    IOBluetoothSDPUUID *service;
}
@end

@implementation XMLink
- (instancetype)init {
    if ((self = [super init])) {
        lock = [NSCondition new];
        inbox = [NSMutableData data];
        stage = @"Bluetooth permission";
    }
    return self;
}
- (void)fail:(NSString *)reason {
    [lock lock];
    if (!failure) failure = reason;
    [lock signal];
    [lock unlock];
    if (input) dispatch_async(dispatch_get_main_queue(),input);
}
- (void)begin {
    if (stopped) return;
    if (CBManager.authorization == CBManagerAuthorizationDenied ||
        CBManager.authorization == CBManagerAuthorizationRestricted) {
        [self fail:@"Bluetooth permission denied"];
        return;
    }
    for (IOBluetoothDevice *candidate in [IOBluetoothDevice pairedDevices]) {
        if (![candidate.name isEqualToString:@"WF-1000XM5"] || !candidate.isConnected) continue;
        if (device) { [self fail:@"More than one WF-1000XM5 connected"]; return; }
        device = candidate;
    }
    if (!device) { [self fail:@"WF-1000XM5 is not connected"]; return; }
    uuid_t bytes;
    [[[NSUUID alloc] initWithUUIDString:@"956C7B26-D49A-4BA8-B03F-B17D393CB6E2"] getUUIDBytes:bytes];
    service = [IOBluetoothSDPUUID uuidWithBytes:bytes length:sizeof(bytes)];
    [lock lock]; stage = @"Sony service discovery"; [lock unlock];
    if ([device getServiceRecordForUUID:service]) {
        [self sdpQueryComplete:device status:0];
        return;
    }
    IOReturn status = [device performSDPQuery:self];
    if (status != kIOReturnSuccess) [self sdpQueryComplete:device status:status];
}
- (void)sdpQueryComplete:(IOBluetoothDevice *)source status:(IOReturn)status {
    if (stopped || channel) return;
    [lock lock]; stage = @"RFCOMM open"; [lock unlock];
    BluetoothRFCOMMChannelID port = 0;
    IOBluetoothSDPServiceRecord *record = [device getServiceRecordForUUID:service];
    if (!record || [record getRFCOMMChannelID:&port] != kIOReturnSuccess || !port) {
        [self fail:[NSString stringWithFormat:@"Sony control service unavailable (SDP %x)",status]];
        return;
    }
    IOBluetoothRFCOMMChannel *result = nil;
    IOReturn code = [device openRFCOMMChannelAsync:&result withChannelID:port delegate:self];
    channel = result;
    if (code || !channel) [self fail:[NSString stringWithFormat:@"RFCOMM open failed (%x)",code]];
}
- (void)rfcommChannelOpenComplete:(IOBluetoothRFCOMMChannel *)sender status:(IOReturn)status {
    if (status) { [self fail:[NSString stringWithFormat:@"RFCOMM unavailable (%x)",status]]; return; }
    [lock lock];
    opened = true;
    [lock signal];
    [lock unlock];
}
- (void)rfcommChannelClosed:(IOBluetoothRFCOMMChannel *)sender {
    [self fail:@"Bluetooth disconnected"];
}
- (void)rfcommChannelData:(IOBluetoothRFCOMMChannel *)sender data:(void *)data length:(size_t)count {
    [lock lock];
    if (count > 65536 - inbox.length) failure = @"Bluetooth receive buffer full";
    else [inbox appendBytes:data length:count];
    [lock signal];
    [lock unlock];
    if (input) dispatch_async(dispatch_get_main_queue(),input);
}
- (void)send:(NSData *)frame {
    if (stopped) return;
    if (!channel.isOpen || frame.length > channel.getMTU) { [self fail:@"RFCOMM disconnected"]; return; }
    IOReturn code = [channel writeAsync:(void *)frame.bytes length:(UInt16)frame.length refcon:NULL];
    if (code) [self fail:[NSString stringWithFormat:@"Bluetooth write failed (%x)",code]];
}
- (void)rfcommChannelWriteComplete:(IOBluetoothRFCOMMChannel *)sender refcon:(void *)ref status:(IOReturn)status {
    if (status) [self fail:@"Bluetooth write failed"];
}
- (void)stop {
    stopped = true;
    [channel setDelegate:nil];
    [channel closeChannel];
    channel = nil;
}
@end

namespace sony {
void Session::close() {
    if (transport_) {
        XMLink *link = (__bridge_transfer XMLink *)transport_;
        transport_ = nullptr;
        dispatch_async(dispatch_get_main_queue(), ^{ [link stop]; });
    }
    reset();
}
void Session::connectDevice() {
    bool replacing = transport_ != nullptr;
    close();
    XMLink *link = [XMLink new];
    auto notify = onInput;
    link->input = ^{ if (notify) notify(); };
    transport_ = (__bridge_retained void *)link;
    // macOS keeps a closing channel in its per-device table until the
    // asynchronous close completes. An immediate open can return that channel.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, replacing ? 500 * NSEC_PER_MSEC : 0),
                   dispatch_get_main_queue(), ^{ [link begin]; });
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:12];
    [link->lock lock];
    while (!link->opened && !link->failure && [link->lock waitUntilDate:deadline]) {}
    NSString *error = link->failure;
    NSString *timeout = [link->stage stringByAppendingString:@" timed out"];
    bool ready = link->opened;
    [link->lock unlock];
    if (error || !ready) throw std::runtime_error(error ? error.UTF8String : timeout.UTF8String);
    handshake();
}
void Session::sendFrame(uint8_t type, uint8_t sequence, const Bytes& payload) {
    auto wire = encode(type,sequence,payload);
    NSData *frame = [NSData dataWithBytes:wire.data() length:wire.size()];
    XMLink *link = (__bridge XMLink *)transport_;
    dispatch_async(dispatch_get_main_queue(), ^{ [link send:frame]; });
}
void Session::poll(int timeoutMs) {
    XMLink *link = (__bridge XMLink *)transport_;
    if (!link) throw std::runtime_error("Bluetooth disconnected");
    [link->lock lock];
    if (timeoutMs && !link->inbox.length && !link->failure)
        [link->lock waitUntilDate:[NSDate dateWithTimeIntervalSinceNow:timeoutMs/1000.0]];
    NSString *error = link->failure;
    NSData *data = link->inbox.length ? [link->inbox copy] : nil;
    [link->inbox setLength:0];
    [link->lock unlock];
    if (error) throw std::runtime_error(error.UTF8String);
    if (data) consume((const uint8_t *)data.bytes,data.length);
}
}

@implementation XMDevice {
    sony::Session session;
    bool online;
}
- (NSDictionary *)execute:(NSString *)command values:(NSArray<NSNumber *> *)values {
    NSString *error = nil;
    void (^callback)(void) = self.onInput;
    session.onInput = [callback] { if (callback) callback(); };
    try {
        if ([command isEqual:@"connect"]) {
            online = false;
            session.connectDevice();
            online = true;
        } else if ([command isEqual:@"close"]) {
            session.close();
            online = false;
        } else if (online) {
            int value = values.firstObject.intValue;
            if ([command isEqual:@"mode"] && value >= 0 && value <= 2) session.setMode(sony::Mode(value));
            else if ([command isEqual:@"speak"]) session.setSpeak(value);
            else if ([command isEqual:@"sidetone"]) session.setSidetone(value);
            else if ([command isEqual:@"preset"]) session.setEqPreset(value);
            else if ([command isEqual:@"bands"] && values.count == 7) {
                auto eq = session.readEq();
                if (eq.preset != value) throw sony::FeatureError("Preset changed. Reopen the equalizer.");
                for (int i = 0; i < 6; ++i) eq.bands[i] = values[i+1].intValue + 10;
                session.setEqBands(eq);
            } else if ([command isEqual:@"refresh"]) {
                session.refresh();
                session.refreshFeatures();
            } else session.poll(0);
        }
    } catch (const std::exception& e) {
        error = @(e.what());
        if (!online || !dynamic_cast<const sony::FeatureError *>(&e)) {
            session.close();
            online = false;
        }
    }
    auto& f = session.features;
    NSMutableDictionary *result = [@{@"online":@(online), @"mode":@(int(session.state.mode)),
        @"firmware":@(f.firmware.c_str()), @"warning":@(f.warning.c_str())} mutableCopy];
    if (error) result[@"error"] = error;
    if (f.leftConnected.value_or(true) && f.left.percent) result[@"left"] = @(*f.left.percent);
    if (f.rightConnected.value_or(true) && f.right.percent) result[@"right"] = @(*f.right.percent);
    if (f.cradle.percent) result[@"case"] = @(*f.cradle.percent);
    if (f.speak) result[@"speak"] = @(*f.speak);
    if (f.sidetone) result[@"sidetone"] = @(*f.sidetone);
    if (f.equalizer && f.eqAvailable.value_or(false)) {
        NSMutableArray *bands = [NSMutableArray array], *presets = [NSMutableArray array];
        for (auto v : f.equalizer->bands) [bands addObject:@(v-10)];
        for (auto id : f.eqCapabilities.presets) [presets addObject:@(id)];
        result[@"preset"] = @(f.equalizer->preset);
        result[@"bands"] = bands;
        result[@"presets"] = presets;
    }
    return result;
}
@end
