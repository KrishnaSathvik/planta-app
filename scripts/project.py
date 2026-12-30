"""Writes Garden.xcodeproj. Folders are synced by Xcode, so adding a file needs nothing here. Run: python3 scripts/project.py"""
import hashlib, os
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); BASE = 'app.gardencompanion'
def i(s): return hashlib.sha1(('garden/' + s).encode()).hexdigest()[:24].upper()
T = [ # name, folder(s), product type, ext, dependencies
 ('Garden', ['Garden', 'Shared'], 'com.apple.product-type.application', 'app', ['GardenWidgets', 'GardenWatch']),
 ('GardenWidgets', ['GardenWidgets', 'Shared'], 'com.apple.product-type.app-extension', 'appex', []),
 ('GardenWatch', ['GardenWatch', 'Shared'], 'com.apple.product-type.application', 'app', []),
 ('GardenUITests', ['GardenUITests'], 'com.apple.product-type.bundle.ui-testing', 'xctest', ['Garden']),
]
kind = {'app': 'wrapper.application', 'appex': 'wrapper.app-extension', 'xctest': 'wrapper.cfbundle'}
phone = {'SUPPORTED_PLATFORMS': 'iphoneos iphonesimulator', 'SUPPORTS_MACCATALYST': 'NO', 'SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD': 'NO', 'TARGETED_DEVICE_FAMILY': '1', 'PRODUCT_NAME': '$(TARGET_NAME)'}
watch = {'SDKROOT': 'watchos', 'SUPPORTED_PLATFORMS': 'watchos watchsimulator', 'TARGETED_DEVICE_FAMILY': '4', 'SKIP_INSTALL': 'YES', 'PRODUCT_NAME': '$(TARGET_NAME)'}
S = {
 'Garden': {**phone, 'ASSETCATALOG_COMPILER_APPICON_NAME': 'AppIcon', 'ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME': 'AccentColor', 'CODE_SIGN_ENTITLEMENTS': 'Config/Garden.entitlements', 'INFOPLIST_FILE': 'Config/Garden-Info.plist', 'INFOPLIST_KEY_CFBundleDisplayName': '$(APP_NAME)', 'INFOPLIST_KEY_LSApplicationCategoryType': 'public.app-category.lifestyle',
   'INFOPLIST_KEY_NSCameraUsageDescription': 'To take pictures of your plants and seed packets. They stay on this phone.', 'INFOPLIST_KEY_NSLocationWhenInUseUsageDescription': 'To find your frost dates, planting times and weather.', 'INFOPLIST_KEY_NSSpeechRecognitionUsageDescription': 'So you can ask a question by talking. You can change the words before you send them.', 'INFOPLIST_KEY_NSMicrophoneUsageDescription': 'So you can ask a question by talking.',
   'INFOPLIST_KEY_UIApplicationSceneManifest_Generation': 'YES', 'INFOPLIST_KEY_UILaunchScreen_Generation': 'YES', 'INFOPLIST_KEY_UISupportedInterfaceOrientations': 'UIInterfaceOrientationPortrait', 'LD_RUNPATH_SEARCH_PATHS': '$(inherited) @executable_path/Frameworks', 'PRODUCT_BUNDLE_IDENTIFIER': BASE},
 'GardenWidgets': {**phone, 'APPLICATION_EXTENSION_API_ONLY': 'YES', 'CODE_SIGN_ENTITLEMENTS': 'Config/Garden.entitlements', 'INFOPLIST_FILE': 'Config/Widgets-Info.plist', 'INFOPLIST_KEY_CFBundleDisplayName': '$(APP_NAME)', 'LD_RUNPATH_SEARCH_PATHS': '$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks', 'PRODUCT_BUNDLE_IDENTIFIER': BASE + '.widgets', 'SKIP_INSTALL': 'YES'},
 'GardenWatch': {**watch, 'ASSETCATALOG_COMPILER_APPICON_NAME': 'AppIcon', 'INFOPLIST_FILE': 'Config/Watch-Info.plist', 'INFOPLIST_KEY_CFBundleDisplayName': '$(APP_NAME)', 'INFOPLIST_KEY_UISupportedInterfaceOrientations': 'UIInterfaceOrientationPortrait', 'INFOPLIST_KEY_WKCompanionAppBundleIdentifier': BASE, 'LD_RUNPATH_SEARCH_PATHS': '$(inherited) @executable_path/Frameworks', 'PRODUCT_BUNDLE_IDENTIFIER': BASE + '.watch'},
 'GardenUITests': {**phone, 'PRODUCT_BUNDLE_IDENTIFIER': BASE + '.uitests', 'TEST_TARGET_NAME': 'Garden'},
}
common = {'ALWAYS_SEARCH_USER_PATHS': 'NO', 'CLANG_ENABLE_MODULES': 'YES', 'CLANG_ENABLE_OBJC_ARC': 'YES', 'CODE_SIGN_STYLE': 'Automatic', 'CURRENT_PROJECT_VERSION': '1', 'DEVELOPMENT_TEAM': '', 'ENABLE_USER_SCRIPT_SANDBOXING': 'YES', 'GENERATE_INFOPLIST_FILE': 'YES', 'IPHONEOS_DEPLOYMENT_TARGET': '26.0', 'WATCHOS_DEPLOYMENT_TARGET': '26.0', 'MARKETING_VERSION': '1.0', 'SDKROOT': 'iphoneos', 'SWIFT_APPROACHABLE_CONCURRENCY': 'YES', 'SWIFT_DEFAULT_ACTOR_ISOLATION': 'MainActor', 'SWIFT_EMIT_LOC_STRINGS': 'NO', 'SWIFT_VERSION': '5.0'}
P = {'Debug': {**common, 'DEBUG_INFORMATION_FORMAT': 'dwarf', 'ENABLE_TESTABILITY': 'YES', 'GCC_OPTIMIZATION_LEVEL': '0', 'ONLY_ACTIVE_ARCH': 'YES', 'SWIFT_ACTIVE_COMPILATION_CONDITIONS': 'DEBUG $(inherited)', 'SWIFT_OPTIMIZATION_LEVEL': '-Onone'}, 'Release': {**common, 'DEBUG_INFORMATION_FORMAT': 'dwarf-with-dsym', 'SWIFT_COMPILATION_MODE': 'wholemodule', 'VALIDATE_PRODUCT': 'YES'}}
o = []; a = o.append
def cfg(key, name, d, base=''): a(f'\t\t{i(key)} = {{isa = XCBuildConfiguration; {base}buildSettings = {{' + ' '.join(f'{k} = "{v}";' for k, v in sorted(d.items())) + f'}}; name = {name}; }};')
def lst(key, a1, a2): a(f'\t\t{i(key)} = {{isa = XCConfigurationList; buildConfigurations = ({i(a1)}, {i(a2)}, ); defaultConfigurationIsVisible = 0; defaultConfigurationName = Release; }};')
kits = [t for t in T if t[0] != 'GardenUITests']
for n, *_ in kits: a(f'\t\t{i("kitfile"+n)} = {{isa = PBXBuildFile; productRef = {i("kit"+n)}; }};'); a(f'\t\t{i("kit"+n)} = {{isa = XCSwiftPackageProductDependency; productName = GardenKit; }};')
for n in ('GardenWidgets', 'GardenWatch'): a(f'\t\t{i("embed"+n)} = {{isa = PBXBuildFile; fileRef = {i("prod"+n)}; settings = {{ATTRIBUTES = (RemoveHeadersOnCopy, ); }}; }};')
a(f'\t\t{i("copyW")} = {{isa = PBXCopyFilesBuildPhase; buildActionMask = 2147483647; dstPath = ""; dstSubfolderSpec = 13; files = ({i("embedGardenWidgets")}, ); name = "Embed Foundation Extensions"; runOnlyForDeploymentPostprocessing = 0; }};')
a(f'\t\t{i("copyWatch")} = {{isa = PBXCopyFilesBuildPhase; buildActionMask = 2147483647; dstPath = "$(CONTENTS_FOLDER_PATH)/Watch"; dstSubfolderSpec = 16; files = ({i("embedGardenWatch")}, ); name = "Embed Watch Content"; runOnlyForDeploymentPostprocessing = 0; }};')
for f in sorted({f for t in T for f in t[1]}): a(f'\t\t{i("folder"+f)} = {{isa = PBXFileSystemSynchronizedRootGroup; path = {f}; sourceTree = "<group>"; }};')
for n, folders, ty, ext, deps in T:
    a(f'\t\t{i("prod"+n)} = {{isa = PBXFileReference; explicitFileType = "{kind[ext]}"; includeInIndex = 0; path = {n}.{ext}; sourceTree = BUILT_PRODUCTS_DIR; }};')
    kit = n != 'GardenUITests'
    a(f'\t\t{i("src"+n)} = {{isa = PBXSourcesBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; }};')
    a(f'\t\t{i("res"+n)} = {{isa = PBXResourcesBuildPhase; buildActionMask = 2147483647; files = (); runOnlyForDeploymentPostprocessing = 0; }};')
    a(f'\t\t{i("fw"+n)} = {{isa = PBXFrameworksBuildPhase; buildActionMask = 2147483647; files = ({i("kitfile"+n)+", " if kit else ""}); runOnlyForDeploymentPostprocessing = 0; }};')
    for d in deps:
        a(f'\t\t{i("proxy"+n+d)} = {{isa = PBXContainerItemProxy; containerPortal = {i("project")}; proxyType = 1; remoteGlobalIDString = {i("target"+d)}; remoteInfo = {d}; }};')
        a(f'\t\t{i("dep"+n+d)} = {{isa = PBXTargetDependency; target = {i("target"+d)}; targetProxy = {i("proxy"+n+d)}; }};')
    phases = [i('src'+n), i('fw'+n), i('res'+n)] + ([i('copyW'), i('copyWatch')] if n == 'Garden' else [])
    a(f'\t\t{i("target"+n)} = {{isa = PBXNativeTarget; buildConfigurationList = {i("list"+n)}; buildPhases = ({", ".join(phases)}, ); buildRules = (); dependencies = ({"".join(i("dep"+n+d)+", " for d in deps)}); fileSystemSynchronizedGroups = ({"".join(i("folder"+f)+", " for f in folders)}); name = {n}; packageProductDependencies = ({i("kit"+n)+", " if kit else ""}); productName = {n}; productReference = {i("prod"+n)}; productType = "{ty}"; }};')
    for c in ('Debug', 'Release'): cfg('cfg'+n+c, c, S[n])
    lst('list'+n, 'cfg'+n+'Debug', 'cfg'+n+'Release')
for c in ('Debug', 'Release'): cfg('proj'+c, c, P[c], f'baseConfigurationReference = {i("name")}; ')
lst('listproject', 'projDebug', 'projRelease')
a(f'\t\t{i("name")} = {{isa = PBXFileReference; lastKnownFileType = text.xcconfig; path = Config/Name.xcconfig; sourceTree = "<group>"; }};')
a(f'\t\t{i("pkgref")} = {{isa = XCLocalSwiftPackageReference; relativePath = Packages/GardenKit; }};')
a(f'\t\t{i("products")} = {{isa = PBXGroup; children = ({"".join(i("prod"+t[0])+", " for t in T)}); name = Products; sourceTree = "<group>"; }};')
a(f'\t\t{i("main")} = {{isa = PBXGroup; children = ({i("name")}, {"".join(i("folder"+f)+", " for f in sorted({f for t in T for f in t[1]}))}{i("products")}, ); sourceTree = "<group>"; }};')
a(f'\t\t{i("project")} = {{isa = PBXProject; attributes = {{BuildIndependentTargetsInParallel = 1; LastUpgradeCheck = 2700; TargetAttributes = {{{i("targetGardenUITests")} = {{TestTargetID = {i("targetGarden")}; }}; }}; }}; buildConfigurationList = {i("listproject")}; developmentRegion = en; hasScannedForEncodings = 0; knownRegions = (en, Base, ); mainGroup = {i("main")}; packageReferences = ({i("pkgref")}, ); preferredProjectObjectVersion = 77; productRefGroup = {i("products")}; projectDirPath = ""; projectRoot = ""; targets = ({"".join(i("target"+t[0])+", " for t in T)}); }};')
os.makedirs(f'{root}/Garden.xcodeproj/xcshareddata/xcschemes', exist_ok=True)
open(f'{root}/Garden.xcodeproj/project.pbxproj', 'w').write('// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {\n\t};\n\tobjectVersion = 77;\n\tobjects = {\n' + '\n'.join(o) + f'\n\t}};\n\trootObject = {i("project")};\n}}\n')
def ref(n, ext): return f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{i("target"+n)}" BuildableName="{n}.{ext}" BlueprintName="{n}" ReferencedContainer="container:Garden.xcodeproj"/>'
def scheme(n, tests):
    t = f'<Testables><TestableReference skipped="NO">{ref("GardenUITests","xctest")}</TestableReference></Testables>' if tests else ''
    open(f'{root}/Garden.xcodeproj/xcshareddata/xcschemes/{n}.xcscheme', 'w').write(f'<?xml version="1.0" encoding="UTF-8"?>\n<Scheme LastUpgradeVersion="2700" version="1.7"><BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{ref(n,"app")}</BuildActionEntry></BuildActionEntries></BuildAction><TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.PosixSpawn" shouldUseLaunchSchemeArgsEnv="YES">{t}</TestAction><LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.DebuggerFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{ref(n,"app")}</BuildableProductRunnable></LaunchAction><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/></Scheme>\n')
scheme('Garden', True); scheme('GardenWatch', False)
