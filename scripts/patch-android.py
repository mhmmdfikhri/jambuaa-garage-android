from pathlib import Path
import re, shutil
p = Path('android/app/src/main/java/com/jambuaagarage/app')
p.mkdir(parents=True, exist_ok=True)
shutil.copy2('android-custom/com/jambuaagarage/app/JGGalleryPlugin.java', p / 'JGGalleryPlugin.java')
main = p / 'MainActivity.java'
if not main.exists():
    raise SystemExit('MainActivity.java tidak ditemukan.')
s = main.read_text()
if 'JGGalleryPlugin' not in s:
    s = s.replace('import com.getcapacitor.BridgeActivity;', 'import com.getcapacitor.BridgeActivity;\nimport com.jambuaagarage.app.JGGalleryPlugin;')
    if 'import android.os.Bundle;' not in s:
        s = s.replace('package com.jambuaagarage.app;', 'package com.jambuaagarage.app;\n\nimport android.os.Bundle;')
    if 'public void onCreate(' in s:
        s = re.sub(r'(public void onCreate\(Bundle savedInstanceState\)\s*\{)', r'\1\n        registerPlugin(JGGalleryPlugin.class);', s, count=1)
    else:
        s = re.sub(r'(public class MainActivity extends BridgeActivity\s*\{)', r'\1\n    @Override\n    public void onCreate(Bundle savedInstanceState) {\n        registerPlugin(JGGalleryPlugin.class);\n        super.onCreate(savedInstanceState);\n    }\n', s, count=1)
    main.write_text(s)
print('Plugin Galeri Android berhasil dipasang.')
