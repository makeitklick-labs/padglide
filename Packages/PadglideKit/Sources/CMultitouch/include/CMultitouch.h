// Deklarationen für Apples privates MultitouchSupport.framework.
// Nicht dokumentiert; Aufbau wie in den offenen Projekten, die es nutzen.
#ifndef CMULTITOUCH_H
#define CMULTITOUCH_H

#include <CoreFoundation/CoreFoundation.h>
#include <stdbool.h>
#include <stdint.h>

typedef struct { float x; float y; } MTPoint;
typedef struct { MTPoint position; MTPoint velocity; } MTVector;

typedef struct {
    int32_t frame;
    double timestamp;
    int32_t pathIndex;
    int32_t state;
    int32_t fingerID;
    int32_t handID;
    MTVector normalized;   // Position 0…1 und Geschwindigkeit
    float zTotal;
    int32_t field9;
    float angle;
    float majorAxis;
    float minorAxis;
    MTVector absolute;     // Millimeter
    int32_t field14;
    int32_t field15;
    float zDensity;
} MTTouch;

typedef void *MTDeviceRef;
typedef int (*MTContactCallbackFunction)(MTDeviceRef device, MTTouch *touches, int count, double timestamp, int frame);

CFMutableArrayRef MTDeviceCreateList(void);
void MTRegisterContactFrameCallback(MTDeviceRef device, MTContactCallbackFunction callback);
void MTUnregisterContactFrameCallback(MTDeviceRef device, MTContactCallbackFunction callback);
int MTDeviceStart(MTDeviceRef device, int mode);   // 0 = started
int MTDeviceStop(MTDeviceRef device);
bool MTDeviceIsBuiltIn(MTDeviceRef device);
int MTDeviceGetSensorSurfaceDimensions(MTDeviceRef device, int *width, int *height);
int MTDeviceGetDeviceID(MTDeviceRef device, uint64_t *deviceID);

CFTypeRef MTActuatorCreateFromDeviceID(uint64_t deviceID);
int MTActuatorOpen(CFTypeRef actuator);
int MTActuatorClose(CFTypeRef actuator);
int MTActuatorActuate(CFTypeRef actuator, int32_t actuationID, uint32_t unknown1, float unknown2, float unknown3);

#endif
