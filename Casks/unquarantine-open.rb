cask "unquarantine-open" do
  version "1.0.0"
  sha256 :no_check # Reemplazar con el SHA256 de UnquarantineOpen-1.0.0.zip tras publicar el release v1.0.0

  url "https://github.com/lost-traveler/macos-finder-unquarantine/releases/download/v#{version}/UnquarantineOpen-#{version}.zip"
  name "UnquarantineOpen"
  desc "Finder context menu extension to strip macOS quarantine and open unsigned apps"
  homepage "https://github.com/lost-traveler/macos-finder-unquarantine"

  depends_on macos: ">= :ventura"

  app "UnquarantineOpen.app"

  postflight do
    app_path = "#{appdir}/UnquarantineOpen.app"
    ext_path = "#{app_path}/Contents/PlugIns/UnquarantineFinderExt.appex"
    ext_id = "com.luismercado.UnquarantineOpen.FinderExt"
    lsregister = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"

    system_command "/usr/bin/xattr", args: ["-cr", app_path]
    system_command lsregister, args: ["-f", "-R", "-trusted", app_path]
    system_command "/usr/bin/open", args: ["-a", app_path]
    sleep 2
    system_command "/usr/bin/pluginkit", args: ["-a", ext_path], must_succeed: false
    system_command "/usr/bin/pluginkit", args: ["-e", "use", "-i", ext_id], must_succeed: false
    system_command "/usr/bin/killall", args: ["Finder"], must_succeed: false
  end

  uninstall script: {
    executable: "/bin/zsh",
    args: [
      "-c",
      <<~EOS
        /usr/bin/pluginkit -e ignore -i com.luismercado.UnquarantineOpen.FinderExt || true
        /usr/bin/pluginkit -r "#{appdir}/UnquarantineOpen.app/Contents/PlugIns/UnquarantineFinderExt.appex" || true
        /usr/bin/killall Finder || true
      EOS
    ],
  }

  caveats <<~EOS
    If the context menu entry does not appear immediately, enable it in:
      System Settings -> General -> Login Items & Extensions -> Finder Extensions

    Note: macOS hides FinderSync extensions inside iCloud Drive's synced Desktop & Documents folders.
  EOS
end
