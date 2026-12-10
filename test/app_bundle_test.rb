# frozen_string_literal: true

require 'minitest/autorun'
require 'tmpdir'
require_relative '../lib/pomodoro/app_bundle'
require_relative '../lib/pomodoro/mac_integration'

class AppBundleTest < Minitest::Test
  def test_builds_a_complete_bundle
    Dir.mktmpdir do |dir|
      path = Pomodoro::AppBundle.new(dir, project_root: "/Users/me/it's here", ruby: '/opt/ruby/bin/ruby').build
      contents = File.join(path, 'Contents')

      assert_equal File.join(dir, 'Pomodoro.app'), path
      assert File.file?(File.join(contents, 'Resources', 'pomodoro.icns'))

      plist = File.read(File.join(contents, 'Info.plist'))
      assert_includes plist, '<key>CFBundleName</key><string>Pomodoro</string>'
      assert_includes plist, '<key>CFBundleIconFile</key><string>pomodoro</string>'
      assert_includes plist, '<key>CFBundleExecutable</key><string>Pomodoro</string>'

      launcher = File.join(contents, 'MacOS', 'Pomodoro')
      assert File.executable?(launcher)
      script = File.read(launcher)
      assert_includes script, "exec '/opt/ruby/bin/ruby' '/Users/me/it'\\''s here/bin/pomodoro'"
      system('bash', '-n', launcher) || flunk('launcher script has a syntax error')
    end
  end

  def test_rebuild_replaces_existing_bundle
    Dir.mktmpdir do |dir|
      bundle = Pomodoro::AppBundle.new(dir)
      bundle.build
      File.write(File.join(bundle.path, 'stale'), 'x')
      bundle.build
      refute File.exist?(File.join(bundle.path, 'stale'))
    end
  end
end

class MacIntegrationTest < Minitest::Test
  def test_detects_platform
    assert Pomodoro::MacIntegration.mac?('darwin23')
    refute Pomodoro::MacIntegration.mac?('linux-gnu')
  end

  def test_is_a_safe_no_op_off_macos
    skip 'runs only off macOS' if Pomodoro::MacIntegration.mac?
    assert_nil Pomodoro::MacIntegration.apply_app_name('Pomodoro')
    assert_nil Pomodoro::MacIntegration.apply_dock_icon('/nope.png')
  end

  def test_autorelease_pool_yields_and_returns_the_block_value
    assert_equal 42, Pomodoro::MacIntegration.with_autorelease_pool { 42 }
    assert_raises(RuntimeError) { Pomodoro::MacIntegration.with_autorelease_pool { raise 'boom' } }
  end
end
