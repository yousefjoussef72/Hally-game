# THE STILL HOUR 4.1 — THE ECHO MAZE

مشروع لعبة رعب نفسي واستكشاف ثلاثية الأبعاد مبني باستخدام **Godot 4.8**، وموجّه أساسًا إلى Android.

## فتح المشروع

افتح `project.godot` باستخدام Godot 4.8 ثم شغّل المشهد الرئيسي `scenes/Main.tscn`.

## محتوى النسخة

- حملة من ست مناطق مترابطة ونهايات متعددة.
- فصل **The Echo Maze** بعد بوابة المسبح، مع حواجز متعرجة ومفاتيح تفاعلية ولغز ترتيبها: ECHO ثم TIDE ثم STILL.
- تحكم باللمس على الهاتف، وحركة ولوحة مفاتيح على الكمبيوتر.
- مؤثرات صوتية بصيغة Ogg Vorbis لتقليل حجم الملفات مع الاحتفاظ بالصوت داخل المشروع.

## ملاحظات التطوير

هذه نسخة تطوير وليست إصدارًا نهائيًا. تم فحص سلامة أرشيف المصدر ومراجعة وجود الملفات المشار إليها. لم يتم تشغيل المشروع أو تصديره باستخدام Godot 4.8 في بيئة إعداد الملفات؛ يجب اختباره على الجهاز المستهدف قبل اعتماد النسخة. راجع `VALIDATION_AR.md` و`CHANGELOG_AR.md`.

مجلد Vercel يعرض صفحة تعريفية فقط؛ نسخة الويب القابلة للعب تحتاج إلى تصدير Godot Web منفصل.


## خامات الرسوم للمنطقة الأولى

يحمّل سير بناء Android خامات أرضية البلاط والجص المتآكل من Poly Haven تلقائيًا قبل استيراد المشروع. الخامات مجانية بترخيص CC0 ومذكورة في `ASSET_CREDITS.md`. لتحضير المشروع محليًا، شغّل `bash scripts/fetch_visual_assets.sh` قبل فتحه في Godot.


## Campaign-wide visual pass

All six areas now have zone-specific PBR floor materials and tinted plaster wall materials. The pool retains its wet tile treatment; Yellow Complex uses worn carpet, Dead Mall terrazzo, Endless Hotel weathered wood, Forgotten School worn concrete, and Arrival Terminal a cooler concrete surface. Reflection probes are placed per campaign zone. Textures are downloaded by the Android workflow before Godot imports the project.


Android visual campaign test package ID: `com.thestillhour.game.visualzones` (version 0.2). It is intentionally separate from earlier test APKs so it can be installed alongside them.


## THE ECHO MAZE — wide-scale rebuild (v0.3)

The first maze has been rebuilt as an 11 × 13-cell labyrinth with 14-metre cells (154 × 182 metres overall). It has a deterministic carved route, cross-links, loops, dead ends, three wide atria, 9–17 metre walls, an open overhead superstructure, industrial service ducts, sparse practical lighting, a reflective flooded atrium, and three relay stations distributed along a computed start-to-exit path. The exit and all later campaign zones have been moved beyond the expanded maze so the maze does not overlap Yellow Complex.

The maze uses CC0 Poly Haven concrete floor and wall PBR maps. This is a large procedural architectural environment with textured surfaces, not a finished scanned AAA environment. Collision traversal, puzzle difficulty and Android frame rate still need an on-device play-test.


Android maze test build: version 0.3, package ID `com.thestillhour.game.visualzones`, build number 3.
