# توقيع تحديثات الكاشير على Windows

مفتاح مشروع `RiyadAlshaafi/web-menu` جاهز. استخدم القسم الأول لكل تحديث. القسمان التاليان لإعداد مشروع جديد أو استرجاع مفتاح موجود.

## عند كل إصدار

1. ارفع رقم الإصدار في `pubspec.yaml`، ثم ارفع التغييرات إلى فرع `main`. لأول إصدار محمي، تأكد أن الفرع يحتوي أيضًا على [إعداد التوقيع](../.github/workflows/windows-release.yml) و[سكربت التوقيع](../tool/sign_windows_release.mjs) وتعديلات برنامج التحديث.
2. افتح GitHub ← **Actions** ← **Windows release** ← **Run workflow**. اختر `main` وشغّل الإصدار مرة واحدة.
3. انتظر نجاح خطوة **Sign the release manifest** واكتمال النشر. افتح **Releases** وتأكد من وجود ملف التثبيت وملف `latest.json` لنفس الإصدار. يحتوي الأخير على `signature` و`sha256`.
4. أول مرة فقط، وزّع النسخة التي تحتوي المفتاح العام عبر قناتك الموثوقة. في الإصدارات التالية يتحقق الكاشير تلقائيًا من توقيع رقم الإصدار والرابط وبصمة الملف، ثم يفحص الملف مجددًا قبل تشغيله.

احتفظ بنفس المفتاح. التوقيع يحمي التحديث داخل الكاشير، وقد يعرض Windows عبارة «ناشر غير معروف» أثناء التثبيت اليدوي. لتفاصيل إصدار تجريبي أو مستقر راجع [دليل الإصدارات](RELEASING.md).

## إعداد المفتاح مرة واحدة لمشروع جديد

تحتاج إلى Windows وPowerShell وNode.js وGitHub CLI وحساب يملك صلاحية تعديل إعدادات Actions. نفّذ المقاطع التالية بالترتيب **في نافذة PowerShell نفسها**. عدّل اسم المستودع ومجلد النسخة الاحتياطية للمشروع الجديد. اجعل المجلد خارج مجلد الكود.

### 1. افحص الوجهة قبل إنشاء أي مفتاح

```powershell
$ErrorActionPreference = 'Stop'
$repo = 'RiyadAlshaafi/web-menu'
$backup = Join-Path $env:LOCALAPPDATA 'TawlaSigning/windows-update.dpapi'

gh repo view $repo --json nameWithOwner
if ($LASTEXITCODE) { throw 'تعذّر التحقق من المستودع' }
$secrets = gh secret list --repo $repo --json name --jq '.[].name'
if ($LASTEXITCODE) { throw 'تعذّر فحص الأسرار' }
$vars = gh variable list --repo $repo --json name --jq '.[].name'
if ($LASTEXITCODE) { throw 'تعذّر فحص المتغيرات' }
if (($secrets -contains 'WINDOWS_UPDATE_ED25519_KEY') -or
    ($vars -contains 'WINDOWS_UPDATE_PUBLIC_KEY') -or (Test-Path $backup)) {
    throw 'يوجد إعداد سابق. توقّف واستخدم المفتاح الموجود.'
}
```

### 2. أنشئ المفتاحين واحفظ النسخة المشفّرة

```powershell
$pair = node -e "const c=require('node:crypto'),k=c.generateKeyPairSync('ed25519');console.log(JSON.stringify({secret:k.privateKey.export({type:'pkcs8',format:'der'}).toString('base64'),pub:k.publicKey.export({format:'jwk'}).x}))" | ConvertFrom-Json
if ($LASTEXITCODE -or !$pair.secret -or !$pair.pub) { throw 'فشل توليد المفتاح' }
New-Item -ItemType Directory -Force (Split-Path $backup) | Out-Null
$pair.secret | ConvertTo-SecureString -AsPlainText -Force |
    ConvertFrom-SecureString | Set-Content -LiteralPath $backup -NoClobber
$encrypted = ConvertTo-SecureString (Get-Content -LiteralPath $backup -Raw).Trim()
$restored = [Net.NetworkCredential]::new('', $encrypted).Password
if ($restored -cne $pair.secret) { throw 'تعذّر التحقق من النسخة الاحتياطية' }
```

تجنّب طباعة `$pair` أو `$restored` أو لصقهما في المحادثات. ملف DPAPI مشفّر لحساب Windows الحالي. نقل الملف وحده إلى جهاز آخر لا يضمن استرجاعه.

### 3. احفظ الإعدادات في GitHub وتحقق منها

```powershell
$pair.secret | gh secret set WINDOWS_UPDATE_ED25519_KEY --repo $repo
if ($LASTEXITCODE) { throw 'فشل حفظ المفتاح الخاص' }
gh variable set WINDOWS_UPDATE_PUBLIC_KEY --body $pair.pub --repo $repo
if ($LASTEXITCODE) { throw 'فشل حفظ المفتاح العام' }
$public = gh variable get WINDOWS_UPDATE_PUBLIC_KEY --repo $repo
if ($LASTEXITCODE -or $public -cne $pair.pub) { throw 'المفتاح العام غير مطابق' }
gh secret list --repo $repo --json name --jq '.[].name'
Remove-Variable pair,restored,encrypted
```

تأكد أن القائمة تتضمن `WINDOWS_UPDATE_ED25519_KEY`. يعرض GitHub اسم السر فقط. عند الإصدار يفحص سكربت التوقيع أن المفتاح الخاص يطابق المفتاح العام المضمّن في التطبيق.

## إذا حُذف سر GitHub وبقي المفتاح العام

افتح PowerShell على الجهاز الأصلي بنفس حساب Windows. يعيد هذا المقطع السر بعد مطابقة النسخة الاحتياطية مع المفتاح العام المنشور. إذا اختلف المفتاحان، توقّف قبل تغيير أي إعداد.

```powershell
$repo = 'RiyadAlshaafi/web-menu'
$backup = Join-Path $env:LOCALAPPDATA 'TawlaSigning/windows-update.dpapi'
$encrypted = ConvertTo-SecureString (Get-Content -LiteralPath $backup -Raw -ErrorAction Stop).Trim()
$key = [Net.NetworkCredential]::new('', $encrypted).Password
$expected = gh variable get WINDOWS_UPDATE_PUBLIC_KEY --repo $repo
if ($LASTEXITCODE -or !$expected) { throw 'تعذّر قراءة المفتاح العام' }
$actual = $key | node -e "const c=require('node:crypto'),b=Buffer.from(require('fs').readFileSync(0,'utf8').trim(),'base64');console.log(c.createPublicKey(c.createPrivateKey({key:b,format:'der',type:'pkcs8'})).export({format:'jwk'}).x)"
if ($LASTEXITCODE -or $actual -cne $expected) { throw 'النسخة لا تطابق مفتاح المشروع' }
$key | gh secret set WINDOWS_UPDATE_ED25519_KEY --repo $repo
if ($LASTEXITCODE) { throw 'فشل استرجاع السر' }
Remove-Variable key,encrypted
```

إذا فقدت المفتاح بالكامل، ستحتاج إلى توزيع نسخة تحمل مفتاحًا عامًا جديدًا عبر قناة موثوقة قبل استئناف التحديث التلقائي.
