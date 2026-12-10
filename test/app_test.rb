# frozen_string_literal: true

require 'minitest/autorun'
require 'tmpdir'

# Load the stub instead of the real gem: these tests check how App drives the UI.
$LOAD_PATH.unshift(File.join(__dir__, 'support'))
require 'libui'
require_relative '../lib/pomodoro/app'

class AppTest < Minitest::Test
  def setup
    LibUI.reset!
    @now = 0.0
    @dir = Dir.mktmpdir
    @app = Pomodoro::App.new(settings_path: File.join(@dir, 'settings.json'), clock: -> { @now })
    @app.run
  end

  def teardown
    FileUtils.rm_rf(@dir)
  end

  # Simulates the LibUI timer firing every 200 ms for the given number of seconds.
  def run_for(seconds)
    (seconds * 5).times do
      @now += 0.2
      LibUI.timer_block.call
    end
  end

  def test_controls_with_callbacks_survive_garbage_collection
    3.times { GC.start(full_mark: true, immediate_sweep: true) }

    assert_equal 5, LibUI.callback_owners.size # window + Start, Skip, Reset, Apply
    assert LibUI.callback_owners.all?(&:weakref_alive?),
           'a control with a callback was garbage collected (would segfault when clicked)'
  end

  def test_idle_app_makes_no_ui_updates
    LibUI.updates.clear
    run_for(8 * 3600) # a whole night without starting the timer

    assert_equal 0, LibUI.total_updates
  end

  def test_paused_app_makes_no_ui_updates
    LibUI.click('Start')
    run_for(10)
    LibUI.click('Start') # pause
    LibUI.updates.clear
    run_for(3600)

    assert_equal 0, LibUI.total_updates
  end

  def test_finished_session_makes_no_ui_updates
    8.times { LibUI.click('Skip') }
    LibUI.updates.clear
    run_for(3600)

    assert_equal 0, LibUI.total_updates
  end

  def test_running_timer_updates_only_what_changes
    LibUI.click('Start')
    LibUI.updates.clear
    run_for(60)

    # Time label and window title change once a second; progress about every 15 s
    # for a 25-minute phase. Nothing else changes.
    assert_equal 60, LibUI.updates[:window_set_title]
    assert_operator LibUI.updates[:label_set_text], :<=, 61
    assert_operator LibUI.updates[:progress_bar_set_value], :<=, 5
    assert_equal 0, LibUI.updates[:button_set_text]
    assert_includes LibUI.texts.values, '24:00 - Focus'
  end
end
