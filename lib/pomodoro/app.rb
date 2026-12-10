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

    def initialize(settings_path: Settings::DEFAULT_PATH, clock: nil)
      @settings_path = settings_path
      settings = Settings.load(settings_path)
      @timer = clock ? Timer.new(settings, clock: clock) : Timer.new(settings)
      @spinboxes = {}
      # What each control currently displays, so render only touches controls whose
      # value changed. Every native text update allocates memory on macOS, so pushing
      # identical text 5x a second all night grew memory without bound.
      @shown = {}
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

      @labels = {}
      @labels[:phase] = append(root, UI.new_label(''))
      @labels[:time] = append(root, UI.new_label(''))
      @progress = append(root, UI.new_progress_bar)
      @labels[:info] = append(root, UI.new_label(''))
      @labels[:status] = append(root, UI.new_label(''))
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
      # AppKit drains its autorelease pool only when user input arrives, not when a timer
      # fires. Give each tick its own pool so an idle app doesn't hoard memory overnight.
      MacIntegration.with_autorelease_pool do
        event = @timer.tick
        handle(event) if event
        render
      end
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
      view = @timer.finished? ? finished_view : phase_view(@timer.current_phase)
      view[:status] = @status_label_text.to_s
      view.each do |key, value|
        next if @shown[key] == value

        @shown[key] = value
        update_control(key, value)
      end
    end

    def update_control(key, value)
      case key
      when :progress then UI.progress_bar_set_value(@progress, value)
      when :button then UI.button_set_text(@start_button, value)
      when :title then UI.window_set_title(@window, value)
      else UI.label_set_text(@labels.fetch(key), value)
      end
    end

    def phase_view(phase)
      time = Pomodoro.format_time(@timer.remaining)
      settings = @timer.settings
      {
        phase: phase.label.upcase,
        time: "⏱  #{time}",
        progress: (@timer.progress * 100).floor.clamp(0, 100),
        info: "Work session #{phase.work_index} of #{settings.short_breaks + 1}  ·  " \
              "Cycle #{phase.cycle} of #{settings.long_breaks}",
        button: start_button_text,
        title: "#{time} - #{phase.label}"
      }
    end

    def finished_view
      {
        phase: 'ALL DONE!',
        time: '⏱  00:00',
        progress: 100,
        info: "Completed #{@timer.work_sessions_total} work sessions",
        button: 'Restart',
        title: "#{NAME} - done"
      }
    end

    def start_button_text
      return 'Pause' if @timer.running?

      @timer.remaining < @timer.current_phase.seconds ? 'Resume' : 'Start'
    end
  end
end
