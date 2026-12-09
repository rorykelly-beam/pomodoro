# frozen_string_literal: true

require 'minitest/autorun'
require 'tmpdir'
require_relative '../lib/pomodoro/settings'
require_relative '../lib/pomodoro/timer'
require_relative '../lib/pomodoro/notifier'

class FakeClock
  attr_accessor :now

  def initialize
    @now = 0.0
  end

  def advance(seconds)
    @now += seconds
  end

  def to_proc
    -> { now }
  end
end

class SettingsTest < Minitest::Test
  def test_defaults
    s = Pomodoro::Settings.new
    assert_equal({ work_minutes: 25, short_break_minutes: 5, long_break_minutes: 15,
                   short_breaks: 3, long_breaks: 1 }, s.to_h)
  end

  def test_rejects_out_of_range_values
    assert_raises(ArgumentError) { Pomodoro::Settings.new(work_minutes: 0) }
    assert_raises(ArgumentError) { Pomodoro::Settings.new(short_breaks: -1) }
    assert_raises(ArgumentError) { Pomodoro::Settings.new(long_breaks: 0) }
  end

  def test_rejects_unknown_keys
    assert_raises(ArgumentError) { Pomodoro::Settings.new(bogus: 1) }
  end

  def test_save_and_load_round_trip
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'settings.json')
      original = Pomodoro::Settings.new(work_minutes: 50, short_breaks: 2, long_breaks: 4)
      original.save(path)
      assert_equal original, Pomodoro::Settings.load(path)
    end
  end

  def test_load_falls_back_to_defaults_on_bad_file
    Dir.mktmpdir do |dir|
      path = File.join(dir, 'settings.json')
      File.write(path, 'not json')
      assert_equal Pomodoro::Settings.new, Pomodoro::Settings.load(path)
      assert_equal Pomodoro::Settings.new, Pomodoro::Settings.load(File.join(dir, 'missing.json'))
    end
  end
end

class ScheduleTest < Minitest::Test
  def kinds(settings)
    Pomodoro::Schedule.build(settings).map(&:kind)
  end

  def test_default_cycle
    assert_equal %i[work short_break work short_break work short_break work long_break],
                 kinds(Pomodoro::Settings.new)
  end

  def test_multiple_long_breaks
    sched = Pomodoro::Schedule.build(Pomodoro::Settings.new(short_breaks: 1, long_breaks: 2))
    assert_equal %i[work short_break work long_break] * 2, sched.map(&:kind)
    assert_equal [1, 1, 1, 1, 2, 2, 2, 2], sched.map(&:cycle)
  end

  def test_zero_short_breaks
    assert_equal %i[work long_break] * 3, kinds(Pomodoro::Settings.new(short_breaks: 0, long_breaks: 3))
  end

  def test_durations
    sched = Pomodoro::Schedule.build(Pomodoro::Settings.new(work_minutes: 30, short_break_minutes: 7,
                                                            long_break_minutes: 20))
    assert_equal [1800, 420, 20 * 60], [sched[0].seconds, sched[1].seconds, sched[-1].seconds]
  end
end

class TimerTest < Minitest::Test
  def setup
    @clock = FakeClock.new
    settings = Pomodoro::Settings.new(work_minutes: 1, short_break_minutes: 1, long_break_minutes: 2,
                                      short_breaks: 1, long_breaks: 1)
    @timer = Pomodoro::Timer.new(settings, clock: @clock.to_proc)
  end

  def test_does_not_count_down_until_started
    @clock.advance(30)
    assert_nil @timer.tick
    assert_in_delta 60, @timer.remaining
  end

  def test_counts_down_and_pauses
    @timer.start
    @clock.advance(20)
    @timer.tick
    assert_in_delta 40, @timer.remaining
    @timer.pause
    @clock.advance(100)
    @timer.tick
    assert_in_delta 40, @timer.remaining
    refute @timer.running?
  end

  def test_phase_change_event
    @timer.start
    @clock.advance(60)
    type, finished, upcoming = @timer.tick
    assert_equal :phase_changed, type
    assert_equal :work, finished.kind
    assert_equal :short_break, upcoming.kind
    assert @timer.running?
  end

  def test_runs_to_session_end
    @timer.start
    events = [60, 60, 60, 120].map do |secs|
      @clock.advance(secs)
      @timer.tick
    end
    assert_equal %i[phase_changed phase_changed phase_changed session_finished], events.map(&:first)
    assert @timer.finished?
    refute @timer.running?
    assert_equal 2, @timer.work_sessions_total
  end

  def test_skip_and_restart_after_finish
    4.times { @timer.skip }
    assert @timer.finished?
    assert_nil @timer.skip
    @timer.start
    assert_equal 0, @timer.index
    assert @timer.running?
  end

  def test_progress
    @timer.start
    @clock.advance(15)
    @timer.tick
    assert_in_delta 0.25, @timer.progress
  end

  def test_changing_settings_resets
    @timer.start
    @timer.skip
    @timer.settings = Pomodoro::Settings.new(short_breaks: 0)
    assert_equal 0, @timer.index
    refute @timer.running?
    assert_equal %i[work long_break], @timer.schedule.map(&:kind)
  end
end

class FormatTimeTest < Minitest::Test
  def test_format
    assert_equal '00:00', Pomodoro.format_time(0)
    assert_equal '00:00', Pomodoro.format_time(-3)
    assert_equal '25:00', Pomodoro.format_time(1500)
    assert_equal '1:01:01', Pomodoro.format_time(3661)
  end
end

class NotifierTest < Minitest::Test
  def test_macos_command_escapes_message
    cmd = Pomodoro::Notifier.command_for('Say "hi"', host_os: 'darwin23')
    assert_equal 'osascript', cmd.first
    assert_includes cmd.last, 'display notification "Say \"hi\""'
  end

  def test_linux_and_unknown
    assert_equal ['notify-send', 'Pomodoro', 'x'], Pomodoro::Notifier.command_for('x', host_os: 'linux-gnu')
    assert_nil Pomodoro::Notifier.command_for('x', host_os: 'mingw32')
  end
end
