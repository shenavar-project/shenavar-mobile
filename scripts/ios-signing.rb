# The release workflow's signing, on its own checkout only: Release builds of Runner and ShenavarWidgets
# switch from automatic signing (what a Mac with Xcode uses) to the Apple Distribution certificate and the
# two App Store profiles it imported (docs/release.md). Each target needs its own profile, which a
# command-line build setting can't give, hence this edit of the project. Never committed.
#
#   ruby scripts/ios-signing.rb <team id> <app profile name> <widgets profile name>
require "xcodeproj"

team, app_profile, widgets_profile = ARGV
abort "usage: #{$PROGRAM_NAME} <team id> <app profile name> <widgets profile name>" unless widgets_profile

project = Xcodeproj::Project.open(File.expand_path("../ios/Runner.xcodeproj", __dir__))
{ "Runner" => app_profile, "ShenavarWidgets" => widgets_profile }.each do |name, profile|
  target = project.targets.find { |t| t.name == name } or abort "no #{name} target (run scripts/ios-project.rb)"
  s = target.build_configuration_list["Release"].build_settings
  s["CODE_SIGN_STYLE"] = "Manual"
  s["DEVELOPMENT_TEAM"] = team
  s["CODE_SIGN_IDENTITY"] = "Apple Distribution"
  s["CODE_SIGN_IDENTITY[sdk=iphoneos*]"] = "Apple Distribution"
  s["PROVISIONING_PROFILE_SPECIFIER"] = profile
end
project.save
# Keep the comment Flutter's Swift Package Manager migration looks for (the gem rewrites it).
pbxproj = File.join(project.path, "project.pbxproj")
File.write(pbxproj, File.read(pbxproj).gsub('/* XCLocalSwiftPackageReference "FlutterGeneratedPluginSwiftPackage" */',
                                           '/* XCLocalSwiftPackageReference "Flutter/ephemeral/Packages/FlutterGeneratedPluginSwiftPackage" */'))
puts "Release: signed by #{team} with «#{app_profile}» and «#{widgets_profile}»"
