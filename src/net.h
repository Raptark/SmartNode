#pragma once
#include "platform.h"
#include <PubSubClient.h>

class Component;

extern PubSubClient mqtt;
extern bool apMode;

void netBegin();
void netLoop();
String baseTopic();
void publishInfo();
void publishDirty();
void mqttPublishEvent(Component* c, const String& ev);
