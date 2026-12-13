#pragma once
#include "platform.h"

class Component;

// بوت تليجرام جوه الجهاز نفسه (من غير سيرفر)
// الإعدادات: telegram.token ، telegram.chats (Chat IDs مفصولة بـ ,) ، telegram.alerts ("alarms" أو "all")
void tgBegin();
void tgLoop();
void tgEvent(Component* c, const String& ev);
