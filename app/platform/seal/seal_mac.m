// The Secure Enclave and CommonCrypto. The system only keeps keys of the Enclave for apps with a
// paper from Apple, which nobody has who builds Atrium alone. So we keep the key ourselves, in the
// locked form that the Enclave hands out. Only the same Enclave can use that. Apple describes this
// for Swift as `dataRepresentation`, but gives its name here, `toid`, only in its own source.
#import <CommonCrypto/CommonCrypto.h>
#import <Foundation/Foundation.h>
#import <Security/Security.h>
#include <unistd.h>
#include "seal.h"

static NSString *const LOCKED_KEY = @"toid";
static const NSInteger CURVE_BITS = 256;

static SecKeyAlgorithm way(void) {
    return kSecKeyAlgorithmECIESEncryptionCofactorVariableIVX963SHA256AESGCM;
}

static size_t put(NSData *data, uint8_t *into, size_t into_len) {
    if (!data || data.length > into_len) return 0;
    [data getBytes:into length:data.length];
    return data.length;
}

uint32_t atrium_seal_is_there(void) { return 1; }

uint32_t atrium_seal_turn(const uint8_t *key, size_t key_len, const uint8_t *from, size_t from_len,
                          uint8_t *into, size_t into_len, uint32_t is_sealing) {
    if (key_len != kCCKeySizeAES256 || from_len != into_len) return 0;
    size_t moved = 0;
    CCCryptorStatus status =
        CCCrypt(is_sealing ? kCCEncrypt : kCCDecrypt, kCCAlgorithmAES, kCCOptionECBMode, key,
                key_len, NULL, from, from_len, into, into_len, &moved);
    return status == kCCSuccess && moved == from_len;
}

size_t atrium_seal_machine(uint8_t *into, size_t into_len) {
    uuid_t machine;
    const struct timespec at_once = {0, 0};
    if (into_len < sizeof machine || gethostuuid(machine, &at_once) != 0) return 0;
    memcpy(into, machine, sizeof machine);
    return sizeof machine;
}

// A list with the locked key and the secret that it locks.
size_t atrium_seal_lock(const uint8_t *secret, size_t secret_len, uint8_t *into, size_t into_len) {
    @autoreleasepool {
        // It works once somebody has logged in, and never on another computer.
        id access = CFBridgingRelease(SecAccessControlCreateWithFlags(
            NULL, kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecAccessControlPrivateKeyUsage, NULL));
        if (!access) return 0;
        NSDictionary *wishes = @{
            (id)kSecAttrKeyType : (id)kSecAttrKeyTypeECSECPrimeRandom,
            (id)kSecAttrKeySizeInBits : @(CURVE_BITS),
            (id)kSecAttrTokenID : (id)kSecAttrTokenIDSecureEnclave,
            (id)kSecPrivateKeyAttrs :
                @{(id)kSecAttrIsPermanent : @NO, (id)kSecAttrAccessControl : access},
        };
        id key = CFBridgingRelease(
            SecKeyCreateRandomKey((__bridge CFDictionaryRef)wishes, NULL));
        if (!key) return 0;
        id open_half = CFBridgingRelease(SecKeyCopyPublicKey((__bridge SecKeyRef)key));
        NSDictionary *about =
            CFBridgingRelease(SecKeyCopyAttributes((__bridge SecKeyRef)key));
        NSData *own = about[LOCKED_KEY];
        if (!open_half || ![own isKindOfClass:NSData.class]) return 0;
        NSData *plain = [NSData dataWithBytes:secret length:secret_len];
        NSData *locked = CFBridgingRelease(SecKeyCreateEncryptedData(
            (__bridge SecKeyRef)open_half, way(), (__bridge CFDataRef)plain, NULL));
        if (!locked) return 0;
        NSData *both = [NSPropertyListSerialization
            dataWithPropertyList:@[ own, locked ]
                          format:NSPropertyListBinaryFormat_v1_0
                         options:0
                           error:nil];
        return put(both, into, into_len);
    }
}

size_t atrium_seal_unlock(const uint8_t *locked, size_t locked_len, uint8_t *into,
                          size_t into_len) {
    @autoreleasepool {
        NSArray *both = [NSPropertyListSerialization
            propertyListWithData:[NSData dataWithBytes:locked length:locked_len]
                         options:NSPropertyListImmutable
                          format:nil
                           error:nil];
        if (![both isKindOfClass:NSArray.class] || both.count != 2) return 0;
        for (id part in both) if (![part isKindOfClass:NSData.class]) return 0;
        NSDictionary *wishes = @{
            (id)kSecAttrKeyType : (id)kSecAttrKeyTypeECSECPrimeRandom,
            (id)kSecAttrKeyClass : (id)kSecAttrKeyClassPrivate,
            (id)kSecAttrTokenID : (id)kSecAttrTokenIDSecureEnclave,
            LOCKED_KEY : both[0],
        };
        id key = CFBridgingRelease(SecKeyCreateWithData(
            (__bridge CFDataRef)NSData.data, (__bridge CFDictionaryRef)wishes, NULL));
        if (!key) return 0;
        NSData *plain = CFBridgingRelease(SecKeyCreateDecryptedData(
            (__bridge SecKeyRef)key, way(), (__bridge CFDataRef)both[1], NULL));
        return put(plain, into, into_len);
    }
}
