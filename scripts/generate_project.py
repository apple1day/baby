#!/usr/bin/env python3
"""Generate the checked-in Xcode project using only Python's standard library.

Normally open Baby.xcodeproj directly. Run this after adding/removing Swift source
files. --check fails if the checked-in project no longer describes the sources.
"""
from __future__ import annotations

import argparse
import hashlib
from pathlib import Path
import sys


ROOT = Path(__file__).resolve().parents[1]


def ident(label: str) -> str:
    return hashlib.sha1(("baby-project:" + label).encode()).hexdigest()[:24].upper()


def quoted(value: str) -> str:
    return '"' + value.replace('\\', '\\\\').replace('"', '\\"') + '"'


def project_contents() -> str:
    app_files = sorted((ROOT / "BabyApp").rglob("*.swift"))
    core_files = sorted((ROOT / "Sources/BabyCore").rglob("*.swift"))
    test_files = sorted((ROOT / "BabyUITests").rglob("*.swift"))
    if not app_files or not core_files or not test_files:
        raise RuntimeError("App, BabyCore and UI test Swift sources must exist before generating the project.")

    objects: list[str] = []

    def add(key: str, isa: str, fields: list[str]) -> None:
        objects.append(f"\t\t{ident(key)} /* {key} */ = {{\n\t\t\tisa = {isa};\n" +
                       "".join(f"\t\t\t{line}\n" for line in fields) + "\t\t};\n")

    def refs(labels: list[str]) -> str:
        return "( " + " ".join(f"{ident(x)} /* {x} */," for x in labels) + " )"

    app_refs, core_refs, test_refs, app_build, core_build, test_build = [], [], [], [], [], []
    for category, paths, base, file_refs, build_refs in [
        ("app", app_files, ROOT / "BabyApp", app_refs, app_build),
        ("core", core_files, ROOT / "Sources/BabyCore", core_refs, core_build),
        ("tests", test_files, ROOT / "BabyUITests", test_refs, test_build),
    ]:
        for path in paths:
            relative = path.relative_to(base).as_posix()
            file_key = f"file:{category}:{relative}"
            build_key = f"build:{category}:{relative}"
            add(file_key, "PBXFileReference", [
                "lastKnownFileType = sourcecode.swift;",
                f"name = {quoted(path.name)};", f"path = {quoted(relative)};",
                'sourceTree = "<group>";',
            ])
            add(build_key, "PBXBuildFile", [f"fileRef = {ident(file_key)};"])
            file_refs.append(file_key)
            build_refs.append(build_key)

    add("assets", "PBXFileReference", [
        "lastKnownFileType = folder.assetcatalog;", 'path = "Resources/Assets.xcassets";',
        'sourceTree = "<group>";',
    ])
    add("assets:build", "PBXBuildFile", [f"fileRef = {ident('assets')};"])
    add("privacy", "PBXFileReference", [
        "lastKnownFileType = text.xml;", 'path = "Resources/PrivacyInfo.xcprivacy";',
        'sourceTree = "<group>";',
    ])
    add("privacy:build", "PBXBuildFile", [f"fileRef = {ident('privacy')};"])
    add("product:app", "PBXFileReference", [
        "explicitFileType = wrapper.application;", "includeInIndex = 0;",
        "path = Baby.app;", "sourceTree = BUILT_PRODUCTS_DIR;",
    ])
    add("product:uitests", "PBXFileReference", [
        "explicitFileType = wrapper.cfbundle;", "includeInIndex = 0;",
        "path = BabyUITests.xctest;", "sourceTree = BUILT_PRODUCTS_DIR;",
    ])
    add("product:core", "PBXFileReference", [
        "explicitFileType = archive.ar;", "includeInIndex = 0;",
        "path = libBabyCore.a;", "sourceTree = BUILT_PRODUCTS_DIR;",
    ])
    add("core:link", "PBXBuildFile", [f"fileRef = {ident('product:core')};"])

    add("group:app", "PBXGroup", [f"children = {refs(app_refs + ['assets', 'privacy'])};",
                                   "path = BabyApp;", 'sourceTree = "<group>";'])
    add("group:core", "PBXGroup", [f"children = {refs(core_refs)};", "name = BabyCore;",
                                    'path = "Sources/BabyCore";', 'sourceTree = "<group>";'])
    add("group:tests", "PBXGroup", [f"children = {refs(test_refs)};", "path = BabyUITests;",
                                     'sourceTree = "<group>";'])
    add("group:products", "PBXGroup", [f"children = {refs(['product:app', 'product:core', 'product:uitests'])};",
                                        "name = Products;", 'sourceTree = "<group>";'])
    add("group:root", "PBXGroup", [f"children = {refs(['group:app', 'group:core', 'group:tests', 'group:products'])};",
                                    'sourceTree = "<group>";'])

    for key, isa, files in [
        ("phase:app:sources", "PBXSourcesBuildPhase", app_build),
        ("phase:app:frameworks", "PBXFrameworksBuildPhase", ["core:link"]),
        ("phase:app:resources", "PBXResourcesBuildPhase", ["assets:build", "privacy:build"]),
        ("phase:core:sources", "PBXSourcesBuildPhase", core_build),
        ("phase:core:frameworks", "PBXFrameworksBuildPhase", []),
        ("phase:tests:sources", "PBXSourcesBuildPhase", test_build),
        ("phase:tests:frameworks", "PBXFrameworksBuildPhase", []),
        ("phase:tests:resources", "PBXResourcesBuildPhase", []),
    ]:
        add(key, isa, ["buildActionMask = 2147483647;", f"files = {refs(files)};",
                       "runOnlyForDeploymentPostprocessing = 0;"])

    for key, target, name in [("app:core", "core", "BabyCore"), ("test", "app", "Baby")]:
        add(f"{key}:proxy", "PBXContainerItemProxy", [
            f"containerPortal = {ident('project')};", "proxyType = 1;",
            f"remoteGlobalIDString = {ident(f'target:{target}')};", f"remoteInfo = {name};",
        ])
        add(f"{key}:dependency", "PBXTargetDependency", [
            f"target = {ident(f'target:{target}')};", f"targetProxy = {ident(f'{key}:proxy')};",
        ])

    for key, name, product_type, product, phases, dependencies in [
        ("app", "Baby", "com.apple.product-type.application", "product:app",
         ["phase:app:sources", "phase:app:frameworks", "phase:app:resources"], ["app:core:dependency"]),
        ("core", "BabyCore", "com.apple.product-type.library.static", "product:core",
         ["phase:core:sources", "phase:core:frameworks"], []),
        ("tests", "BabyUITests", "com.apple.product-type.bundle.ui-testing", "product:uitests",
         ["phase:tests:sources", "phase:tests:frameworks", "phase:tests:resources"], ["test:dependency"]),
    ]:
        add(f"target:{key}", "PBXNativeTarget", [
            f"buildConfigurationList = {ident(f'configlist:{key}')};",
            f"buildPhases = {refs(phases)};", "buildRules = ();",
            f"dependencies = {refs(dependencies)};", f"name = {name};",
            f"productName = {name};",
            f"productReference = {ident(product)};", f"productType = {quoted(product_type)};",
        ])

    common = {
        "CLANG_ENABLE_MODULES": "YES", "CLANG_ENABLE_OBJC_ARC": "YES",
        "CLANG_WARN_BOOL_CONVERSION": "YES", "CLANG_WARN_CONSTANT_CONVERSION": "YES",
        "CLANG_WARN_DOCUMENTATION_COMMENTS": "YES", "CLANG_WARN_EMPTY_BODY": "YES",
        "CLANG_WARN_ENUM_CONVERSION": "YES", "CLANG_WARN_UNREACHABLE_CODE": "YES",
        "GCC_C_LANGUAGE_STANDARD": "gnu17", "GCC_WARN_64_TO_32_BIT_CONVERSION": "YES",
        "GCC_WARN_UNDECLARED_SELECTOR": "YES", "GCC_WARN_UNINITIALIZED_AUTOS": "YES_AGGRESSIVE",
        "IPHONEOS_DEPLOYMENT_TARGET": "17.0", "SDKROOT": "iphoneos",
        "SWIFT_VERSION": "5.0", "ENABLE_USER_SCRIPT_SANDBOXING": "YES",
    }
    app_settings = {
        "ASSETCATALOG_COMPILER_APPICON_NAME": "AppIcon",
        "ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME": "AccentColor",
        "CODE_SIGN_STYLE": "Automatic", "CURRENT_PROJECT_VERSION": "1",
        "GENERATE_INFOPLIST_FILE": "YES", "INFOPLIST_KEY_CFBundleDisplayName": quoted("小芽"),
        "INFOPLIST_KEY_LSApplicationCategoryType": quoted("public.app-category.healthcare-fitness"),
        "INFOPLIST_KEY_UIApplicationSceneManifest_Generation": "YES",
        "INFOPLIST_KEY_UIApplicationSupportsIndirectInputEvents": "YES",
        "INFOPLIST_KEY_UILaunchScreen_Generation": "YES",
        "INFOPLIST_KEY_UISupportedInterfaceOrientations": "UIInterfaceOrientationPortrait",
        "LD_RUNPATH_SEARCH_PATHS": '( "$(inherited)", "@executable_path/Frameworks", )',
        "MARKETING_VERSION": "0.2.0", "PRODUCT_BUNDLE_IDENTIFIER": "com.apple1day.baby",
        "PRODUCT_NAME": '"$(TARGET_NAME)"', "SUPPORTED_PLATFORMS": '"iphoneos iphonesimulator"',
        "SUPPORTS_MACCATALYST": "NO", "SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD": "NO",
        "SWIFT_EMIT_LOC_STRINGS": "YES", "TARGETED_DEVICE_FAMILY": "1",
        "SWIFT_INCLUDE_PATHS": '( "$(inherited)", "$(BUILT_PRODUCTS_DIR)", )',
        "LIBRARY_SEARCH_PATHS": '( "$(inherited)", "$(BUILT_PRODUCTS_DIR)", )',
    }
    # Xcode consumes the same sources as Package.swift through a native target.
    # Keeping it out of Xcode's package graph also avoids package-resolution work
    # between the device build and simulator test invocations in CI.
    core_settings = {
        "CODE_SIGNING_ALLOWED": "NO", "DEFINES_MODULE": "YES",
        "EXECUTABLE_PREFIX": "lib", "MACH_O_TYPE": "staticlib",
        "PRODUCT_MODULE_NAME": "BabyCore", "PRODUCT_NAME": '"$(TARGET_NAME)"',
        "SKIP_INSTALL": "YES", "SUPPORTED_PLATFORMS": '"iphoneos iphonesimulator"',
        "SUPPORTS_MACCATALYST": "NO", "SWIFT_INSTALL_OBJC_HEADER": "NO",
        "TARGETED_DEVICE_FAMILY": "1",
    }
    tests_settings = {
        "CODE_SIGN_STYLE": "Automatic", "GENERATE_INFOPLIST_FILE": "YES",
        "LD_RUNPATH_SEARCH_PATHS": '( "$(inherited)", "@executable_path/Frameworks", "@loader_path/Frameworks", )',
        "PRODUCT_BUNDLE_IDENTIFIER": "com.apple1day.baby.uitests", "PRODUCT_NAME": '"$(TARGET_NAME)"',
        "TEST_TARGET_NAME": "Baby", "TARGETED_DEVICE_FAMILY": "1",
        "SUPPORTED_PLATFORMS": '"iphoneos iphonesimulator"',
    }

    for category, settings in [("project", common), ("app", app_settings),
                               ("core", core_settings), ("tests", tests_settings)]:
        labels = []
        for configuration in ["Debug", "Release"]:
            values = dict(settings)
            if category == "project":
                values.update({
                    "DEBUG_INFORMATION_FORMAT": "dwarf" if configuration == "Debug" else '"dwarf-with-dsym"',
                    "ENABLE_TESTABILITY": "YES" if configuration == "Debug" else "NO",
                    "ONLY_ACTIVE_ARCH": "YES" if configuration == "Debug" else "NO",
                    "SWIFT_OPTIMIZATION_LEVEL": quoted("-Onone" if configuration == "Debug" else "-O"),
                    "SWIFT_COMPILATION_MODE": "singlefile" if configuration == "Debug" else "wholemodule",
                })
                if configuration == "Debug":
                    values["SWIFT_ACTIVE_COMPILATION_CONDITIONS"] = '"DEBUG $(inherited)"'
                    values["GCC_PREPROCESSOR_DEFINITIONS"] = '( "DEBUG=1", "$(inherited)", )'
            key = f"config:{category}:{configuration}"
            labels.append(key)
            setting_text = "buildSettings = {\n" + "".join(
                f"\t\t\t\t{k} = {v};\n" for k, v in sorted(values.items())) + "\t\t\t};"
            add(key, "XCBuildConfiguration", [setting_text, f"name = {configuration};"])
        add(f"configlist:{category}", "XCConfigurationList", [
            f"buildConfigurations = {refs(labels)};", "defaultConfigurationIsVisible = 0;",
            "defaultConfigurationName = Release;",
        ])

    attributes = ("attributes = {\n\t\t\t\tBuildIndependentTargetsInParallel = YES;\n"
                  "\t\t\t\tLastSwiftUpdateCheck = 1600;\n\t\t\t\tLastUpgradeCheck = 1600;\n"
                  "\t\t\t\tTargetAttributes = {\n"
                  f"\t\t\t\t\t{ident('target:app')} = {{ CreatedOnToolsVersion = 16.0; }};\n"
                  f"\t\t\t\t\t{ident('target:core')} = {{ CreatedOnToolsVersion = 16.0; }};\n"
                  f"\t\t\t\t\t{ident('target:tests')} = {{ CreatedOnToolsVersion = 16.0; TestTargetID = {ident('target:app')}; }};\n"
                  "\t\t\t\t};\n\t\t\t};")
    add("project", "PBXProject", [
        attributes, f"buildConfigurationList = {ident('configlist:project')};",
        'compatibilityVersion = "Xcode 14.0";', "developmentRegion = zh-Hans;",
        "hasScannedForEncodings = 0;", 'knownRegions = ( "zh-Hans", en, Base, );',
        f"mainGroup = {ident('group:root')};",
        f"productRefGroup = {ident('group:products')};", 'projectDirPath = "";', 'projectRoot = "";',
        f"targets = {refs(['target:app', 'target:core', 'target:tests'])};",
    ])

    return ("// !$*UTF8*$!\n{\n\tarchiveVersion = 1;\n\tclasses = {};\n\tobjectVersion = 56;\n"
            "\tobjects = {\n" + "".join(objects) + "\t};\n"
            f"\trootObject = {ident('project')} /* project */;\n}}\n")


def scheme_contents() -> str:
    def reference(key: str, name: str, product: str) -> str:
        return (f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{ident(key)}" '
                f'BuildableName="{product}" BlueprintName="{name}" ReferencedContainer="container:Baby.xcodeproj"/>')
    app = reference("target:app", "Baby", "Baby.app")
    core = reference("target:core", "BabyCore", "libBabyCore.a")
    tests = reference("target:tests", "BabyUITests", "BabyUITests.xctest")
    return f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.3">
  <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES">
    <BuildActionEntries>
      <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{core}</BuildActionEntry>
      <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{app}</BuildActionEntry>
      <BuildActionEntry buildForTesting="YES" buildForRunning="NO" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="YES">{tests}</BuildActionEntry>
    </BuildActionEntries>
  </BuildAction>
  <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES">
    <Testables><TestableReference skipped="NO" parallelizable="NO">{tests}</TestableReference></Testables>
  </TestAction>
  <LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES">
    <BuildableProductRunnable runnableDebuggingMode="0">{app}</BuildableProductRunnable>
  </LaunchAction>
  <ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" savedToolIdentifier="" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{app}</BuildableProductRunnable></ProfileAction>
  <AnalyzeAction buildConfiguration="Debug"/>
  <ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>
'''


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Fail without modifying stale project files")
    args = parser.parse_args()
    contents = {
        ROOT / "Baby.xcodeproj/project.pbxproj": project_contents(),
        ROOT / "Baby.xcodeproj/xcshareddata/xcschemes/Baby.xcscheme": scheme_contents(),
    }
    changed = []
    for path, text in contents.items():
        if not path.exists() or path.read_text() != text:
            changed.append(path.relative_to(ROOT).as_posix())
            if not args.check:
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(text)
    if args.check and changed:
        print("Xcode project is stale. Run python3 scripts/generate_project.py:", file=sys.stderr)
        print("\n".join(changed), file=sys.stderr)
        return 1
    print("Xcode project matches sources." if not changed else "Updated " + ", ".join(changed))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

