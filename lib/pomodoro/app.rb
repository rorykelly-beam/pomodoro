# frozen_string_literal: true

require 'libui'
require_relative 'settings'
require_relative 'timer'
require_relative 'notifier'
require_relative 'mac_integration'

module Pomodoro
  # Desktop window built with LibUI (native controls on macOS, Windows and Linux).
  class App
    UI = LibUI
    TICK_MS = 200
    NAME = 'Pomodoro'
    ICON_PNG = File.expand_path('../../assets/pomodoro.png', __dir__)

    def initialize(settings_path: Settings::DEFAULT_PATH)
      @settings_path = settings_path
      @timer = Timer.new(Settings.load(settings_path))
      @spinboxes = {}
      # LibUI stores each callback on the Ruby object of the control it belongs to.
      # Every control with a callback must stay referenced here, otherwise Ruby's GC
      # frees the callback and clicking the control segfaults.
      @controls = []
    end

    def run
      MacIntegration.apply_app_name(NAME)
      UI.init
      MacIntegration.apply_dock_icon(ICON_PNG)
      build_window
      UI.timer(TICK_MS) { on_tick }
      render
      UI.control_show(@window)
      UI.main
      UI.uninit
    end

    private

    # ---- layout -----------------------------------------------------------

    def build_window
      @window = UI.new_window(NAME, 340, 420, 0)
      UI.window_set_margined(@window, 1)
      UI.window_on_closing(@window) do
        UI.quit
        1
      end

      root = UI.new_vertical_box
      UI.box_set_padded(root, 1)
      UI.window_set_child(@window, root)

      @phase_label = append(root, UI.new_label(''))
      @time_label = append(root, UI.new_label(''))
      @progress = append(root, UI.new_progress_bar)
      @info_label = append(root, UI.new_label(''))
      @status_label = append(root, UI.new_label(''))
      UI.box_append(root, build_buttons, 0)
      UI.box_append(root, build_settings, 0)
    end

    def append(box, control)
      UI.box_append(box, control, 0)
      control
    end

    def build_buttons
      row = UI.new_horizontal_box
      UI.box_set_padded(row, 1)
      @start_button = button(row, 'Start') { @timer.toggle }
      button(row, 'Skip') { @timer.skip }
      button(row, 'Reset') { @timer.reset }
      row
    end

    def button(row, text, &action)
      btn = UI.new_button(text)
      UI.button_on_clicked(btn) do
        action.call
        @status_label_text = nil
        render
      end
      UI.box_append(row, btn, 1)
      @controls << btn
      btn
    end

    def build_settings
      group = UI.new_group('Settings')
      UI.group_set_margined(group, 1)
      box = UI.new_vertical_box
      UI.box_set_padded(box, 1)
      form = UI.new_form
      UI.form_set_padded(form, 1)

      Settings::FIELDS.each do |key, spec|
        spinbox = UI.new_spinbox(spec[:min], spec[:max])
        UI.spinbox_set_value(spinbox, @timer.settings.public_send(key))
        UI.form_append(form, spec[:label], spinbox, 0)
        @spinboxes[key] = spinbox
      end

      UI.box_append(box, form, 0)
      apply = UI.new_button('Apply')
      UI.button_on_clicked(apply) { apply_settings }
      UI.box_append(box, apply, 0)
      @controls << apply
      UI.group_set_child(group, box)
      group
    end

    # ---- behaviour ----------------------------------------------------------

    def apply_settings
      values = @spinboxes.transform_values { |spinbox| UI.spinbox_value(spinbox) }
      settings = Settings.new(**values)
      settings.save(@settings_path)
      @timer.settings = settings
      @status_label_text = 'Settings applied, session reset'
      render
    rescue ArgumentError => e
      UI.msg_box_error(@window, 'Invalid settings', e.message)
    end

    def on_tick
      event = @timer.tick
      handle(event) if event
      render
      1 # keep the LibUI timer running
    end

    def handle(event)
      type, finished, upcoming = event
      message =
        if type == :session_finished
          'Session complete! Nice work.'
        else
          "#{finished.label} finished. Time for: #{upcoming.label}"
        end
      @status_label_text = message
      Notifier.notify(message)
    end

    # ---- rendering ----------------------------------------------------------

    def render
      if @timer.finished?
        render_finished
      else
        render_phase(@timer.current_phase)
      end
      UI.label_set_text(@status_label, @status_label_text.to_s)
    end

    def render_phase(phase)
      time = Pomodoro.format_time(@timer.remaining)
      UI.label_set_text(@phase_label, phase.label.upcase)
      UI.label_set_text(@time_label, "⏱  #{time}")
      UI.progress_bar_set_value(@progress, (@timer.progress * 100).round.clamp(0, 100))
      UI.label_set_text(@info_label, "Work session #{phase.work_index} of #{@timer.settings.short_breaks + 1}  ·  " \
                                     "Cycle #{phase.cycle} of #{@timer.settings.long_breaks}")
      UI.button_set_text(@start_button, start_button_text)
      UI.window_set_title(@window, "#{time} - #{phase.label}")
    end

    def render_finished
      UI.label_set_text(@phase_label, 'ALL DONE!')
      UI.label_set_text(@time_label, '⏱  00:00')
      UI.progress_bar_set_value(@progress, 100)
      UI.label_set_text(@info_label, "Completed #{@timer.work_sessions_total} work sessions")
      UI.button_set_text(@start_button, 'Restart')
      UI.window_set_title(@window, "#{NAME} - done")
    end

    def start_button_text
      return 'Pause' if @timer.running?

      @timer.remaining < @timer.current_phase.seconds ? 'Resume' : 'Start'
    end
  end
end
