# Wires what the iOS build needs into ios/Runner.xcodeproj, so neither a Mac nor CI has to click through
# Xcode (the steps ios/ShenavarWidgets/README.md used to list). Safe to run again: each step checks first.
#
#   ruby scripts/ios-project.rb        # needs the xcodeproj gem (CocoaPods ships it; `gem install xcodeproj`)
#
# Runner:
#   - links the core whole: -force_load ios/Frameworks/<platform>/libmobile_ffi.a (scripts/core-ios.sh makes it).
#     Nothing in Swift calls it; Dart finds shenavar_call/shenavar_free with DynamicLibrary.process(), so without
#     -force_load the linker drops them, and with Release's default Strip Style (all) they vanish from the symbol
#     table: STRIP_STYLE = non-global (Flutter's iOS C-interop page). -force_load alone isn't enough: in an app's
#     own executable the linker's dead stripping keeps only what is reached from the entry point, so it dropped
#     the whole core (0.1.0's first iPhone build stayed on the opening screen). -u names the two functions as
#     roots, so they and all they call stay, and the link fails if they are missing. The core's crates use
#     Security and CoreFoundation;
#   - its entitlements (the app group) and its privacy manifest.
# ShenavarWidgets (the WidgetKit extension with the Live Activity, iOS 16.1+): its two Swift files, Info.plist,
#   entitlements, privacy manifest and the two Vazirmatn cuts it asks for; embedded in Runner before "Thin Binary"
#   (after it, Xcode 15+ reports "Cycle inside Runner"), on Flutter's xcconfigs so its version is the app's.
require "xcodeproj"

ROOT = File.expand_path("..", __dir__)
project = Xcodeproj::Project.open(File.join(ROOT, "ios/Runner.xcodeproj"))
runner = project.targets.find { |t| t.name == "Runner" } or abort "no Runner target"
WIDGET = "ShenavarWidgets"
GROUP_ID = "group.ir.shenavar.shenavar"

def file_ref(group, path, source_tree = "<group>")
  group.files.find { |f| f.path == path } || group.new_reference(path, source_tree)
end

# --- Runner ----------------------------------------------------------------------------------------------
runner_group = project.main_group["Runner"]
entitlements = file_ref(runner_group, "Runner.entitlements")
privacy = file_ref(runner_group, "PrivacyInfo.xcprivacy")
runner.resources_build_phase.add_file_reference(privacy, true)

core_flags = ["$(inherited)", "-force_load", "$(PROJECT_DIR)/Frameworks/$(PLATFORM_NAME)/libmobile_ffi.a",
              "-Wl,-u,_shenavar_call", "-Wl,-u,_shenavar_free",
              "-framework", "Security", "-framework", "CoreFoundation"]
runner.build_configurations.each do |c|
  s = c.build_settings
  s["OTHER_LDFLAGS"] = core_flags
  s["STRIP_STYLE"] = "non-global"
  s["CODE_SIGN_ENTITLEMENTS"] = "Runner/Runner.entitlements"
end
_ = entitlements

# --- ShenavarWidgets ---------------------------------------------------------------------------------------
widget = project.targets.find { |t| t.name == WIDGET }
unless widget
  widget = project.new_target(:app_extension, WIDGET, :ios, "16.1", project.products_group, :swift)
  # new_target makes Debug and Release; Flutter builds Profile too.
  unless widget.build_configuration_list["Profile"]
    release = widget.build_configuration_list["Release"]
    profile = project.new(Xcodeproj::Project::Object::XCBuildConfiguration)
    profile.name = "Profile"
    profile.build_settings = release.build_settings.dup
    widget.build_configuration_list.build_configurations << profile
  end
end

wgroup = project.main_group[WIDGET] || project.main_group.new_group(WIDGET, WIDGET)
sources = %w[ShenavarWidgets.swift ShenavarActivity.swift].map { |f| file_ref(wgroup, f) }
widget.source_build_phase.files_references.each { |r| widget.source_build_phase.remove_file_reference(r) unless sources.include?(r) }
sources.each { |r| widget.source_build_phase.add_file_reference(r, true) }
file_ref(wgroup, "Info.plist")
file_ref(wgroup, "#{WIDGET}.entitlements")
wprivacy = file_ref(wgroup, "PrivacyInfo.xcprivacy")
fonts = %w[Vazirmatn-Regular.ttf Vazirmatn-Bold.ttf].map { |f| file_ref(wgroup, "../assets/fonts/#{f}", "SOURCE_ROOT") }
([wprivacy] + fonts).each { |r| widget.resources_build_phase.add_file_reference(r, true) }
# Nothing to link by hand: WidgetKit, SwiftUI and ActivityKit come with their imports. new_target links an
# SDK-pinned Foundation.framework under a new Frameworks/iOS group: take it and the groups away again.
widget.frameworks_build_phase.files.to_a.each { |f| f.remove_from_project }
if (frameworks = project.main_group.children.find { |g| g.display_name == "Frameworks" && g.is_a?(Xcodeproj::Project::Object::PBXGroup) })
  frameworks.recursive_children.select { |c| c.is_a?(Xcodeproj::Project::Object::PBXFileReference) }.each(&:remove_from_project)
  frameworks.recursive_children.reverse_each { |g| g.remove_from_project }
  frameworks.remove_from_project
end

xcconfigs = project.main_group["Flutter"].files.each_with_object({}) { |f, h| h[f.path] = f }
widget.build_configurations.each do |c|
  c.base_configuration_reference = xcconfigs[c.name == "Debug" ? "Flutter/Debug.xcconfig" : "Flutter/Release.xcconfig"]
  s = c.build_settings
  s["PRODUCT_BUNDLE_IDENTIFIER"] = "ir.shenavar.shenavar.#{WIDGET}"
  s["PRODUCT_NAME"] = "$(TARGET_NAME)"
  s["INFOPLIST_FILE"] = "#{WIDGET}/Info.plist"
  s["GENERATE_INFOPLIST_FILE"] = "NO"
  s["CODE_SIGN_ENTITLEMENTS"] = "#{WIDGET}/#{WIDGET}.entitlements"
  s["CODE_SIGN_STYLE"] = "Automatic"
  s["CURRENT_PROJECT_VERSION"] = "$(FLUTTER_BUILD_NUMBER)"
  s["MARKETING_VERSION"] = "$(FLUTTER_BUILD_NAME)"
  s["IPHONEOS_DEPLOYMENT_TARGET"] = "16.1"
  s["TARGETED_DEVICE_FAMILY"] = "1,2"
  s["SWIFT_VERSION"] = "5.0"
  s["SKIP_INSTALL"] = "YES"
  s["APPLICATION_EXTENSION_API_ONLY"] = "YES"
  s["LD_RUNPATH_SEARCH_PATHS"] = ["$(inherited)", "@executable_path/Frameworks", "@executable_path/../../Frameworks"]
  s["SWIFT_OPTIMIZATION_LEVEL"] = c.name == "Debug" ? "-Onone" : "-O"
  s["ENABLE_BITCODE"] = "NO"
  s.delete("ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME")
  s.delete("ASSETCATALOG_COMPILER_WIDGET_BACKGROUND_COLOR_NAME")
end

runner.add_dependency(widget) unless runner.dependencies.any? { |d| d.target == widget }

embed = runner.copy_files_build_phases.find { |p| p.name == "Embed Foundation Extensions" }
unless embed
  embed = runner.new_copy_files_build_phase("Embed Foundation Extensions")
  embed.symbol_dst_subfolder_spec = :plug_ins
end
unless embed.files_references.include?(widget.product_reference)
  embed.add_file_reference(widget.product_reference, true).settings = { "ATTRIBUTES" => ["RemoveHeadersOnCopy"] }
end
# Before "Thin Binary" (Flutter's embed_and_thin script).
phases = runner.build_phases
phases.delete(embed)
thin = phases.index { |p| p.respond_to?(:name) && p.name == "Thin Binary" } || phases.length
phases.insert(thin, embed)

attrs = project.root_object.attributes["TargetAttributes"] ||= {}
attrs[widget.uuid] ||= { "CreatedOnToolsVersion" => "15.0" }

project.save

# Flutter's Swift Package Manager migration finds its package by this exact comment, which the gem rewrites.
pbxproj = File.join(ROOT, "ios/Runner.xcodeproj/project.pbxproj")
text = File.read(pbxproj)
File.write(pbxproj, text.gsub('/* XCLocalSwiftPackageReference "FlutterGeneratedPluginSwiftPackage" */',
                              '/* XCLocalSwiftPackageReference "Flutter/ephemeral/Packages/FlutterGeneratedPluginSwiftPackage" */'))
puts "ios/Runner.xcodeproj: Runner links the core; #{WIDGET} is embedded (#{widget.build_configurations.map(&:name).join(', ')})"
