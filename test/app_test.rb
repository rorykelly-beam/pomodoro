# frozen_string_literal: true

require 'minitest/autorun'
require 'tmpdir'

# Load the stub instead of the real gem: the test only checks how App holds its controls.
$LOAD_PATH.unshift(File.join(__dir__, 'support'))
require 'libui'
require_relative '../lib/pomodoro/app'

class AppTest < Minitest::Test
  def test_controls_with_callbacks_survive_garbage_collection
    LibUI.reset!
    Dir.mktmpdir do |dir|
      app = Pomodoro::App.new(settings_path: File.join(dir, 'settings.json'))
      app.run

      3.times { GC.start(full_mark: true, immediate_sweep: true) }

      assert_equal 5, LibUI.callback_owners.size # window + Start, Skip, Reset, Apply
      assert LibUI.callback_owners.all?(&:weakref_alive?),
             'a control with a callback was garbage collected (would segfault when clicked)'
      refute_nil app # keep the app itself alive until the assertions run
    end
  end
end
