#pragma once
#include "platform.h"

class Component;

// بوت تليجرام جوه الجهاز نفسه (من غير سيرفر)
// الإعدادات: telegram.token ، telegram.chats (Chat IDs مفصولة بـ ,) ، telegram.alerts ("alarms" أو "all")
void tgBegin();
void tgLoop();
void tgEvent(Component* c, const String& ev);

// ntfy: إشعار للموبايل (من تطبيق ntfy) لما يحصل إنذار. الإعدادات: "ntfy": {"topic": "...", "server": "https://ntfy.sh", "all": false}
void ntfyEvent(Component* c, const String& ev);

// الحدث ده إنذار أو تنبيه لازم يوصل؟ (غاز، مية، نار، كارت مرفوض، أو مكوّن عليه notify)
bool isAlert(Component* c, const String& ev);
