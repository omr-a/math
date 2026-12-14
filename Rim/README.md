# Rim

تحكّم بالصوت والسطوع والميديا من **حواف الـ Trackpad**: ضغطة قوية على الحافة ثم سحب.

| الحافة | الوظيفة |
|---|---|
| اليمين | الصوت (سحب) |
| اليسار | السطوع (سحب) |
| الأسفل | سابق / تشغيل-إيقاف / التالي (ضغطة) |
| الزاوية العلوية اليمنى | كتم الصوت |

## التثبيت (أمر واحد)
```bash
xcode-select --install   # مرة واحدة فقط، إن لم تكن مثبّتة
./install.sh
```
يبني التطبيق، وينسخه إلى `/Applications`، ويشغّله. ستجده في شريط القوائم.
لإلغاء التثبيت: اسحب `Rim.app` إلى سلة المحذوفات.

## الهيكل
- `Multitouch.swift` – قراءة اللمس والضغط الخام (MultitouchSupport، عبر dlopen).
- `GestureEngine.swift` – آلة الحالات: armed → sliding، حماية الكف، hold، ticks.
- `SystemControl.swift` – الصوت (CoreAudio)، السطوع (DisplayServices)، مفاتيح الميديا.
- `HUD.swift` – العرض على الشاشة (Liquid Glass على macOS 26، Material قبلها).
- `SettingsView.swift` – النافذة: Overview / Firm Press / Edges / Gestures / Feel / General.

## ملاحظات للتطوير
- وحدة الضغط الخام تختلف بين الأجهزة؛ `Calibrate` يضبط العتبة، ومقياس العرض 0–200 في `PressureMeter`.
- الضغط القوي جداً قد يُحدث نقرة نظام؛ يمكن لاحقاً إضافة CGEventTap لابتلاعها أثناء السحب.
- لا يميّز حالياً بين Trackpad وMagic Mouse في قائمة الأجهزة.
