# frozen_string_literal: true

require_relative 'schedule'

module Pomodoro
  # Formats seconds as MM:SS, or H:MM:SS for an hour or more.
  def self.format_time(seconds)
    seconds = [seconds.round, 0].max
    hours, rest = seconds.divmod(3600)
    minutes, secs = rest.divmod(60)
    return format('%<m>02d:%<s>02d', m: minutes, s: secs) if hours.zero?

    format('%<h>d:%<m>02d:%<s>02d', h: hours, m: minutes, s: secs)
  end

  # UI-independent countdown that walks through a session's phases.
  #
  # Call #tick regularly; it returns an event when something happens:
  #   [:phase_changed, finished_phase, next_phase]
  #   [:session_finished, finished_phase]
  #   nil (nothing happened)
  class Timer
    attr_reader :settings, :schedule, :index, :remaining

    def initialize(settings, clock: -> { Process.clock_gettime(Process::CLOCK_MONOTONIC) })
      @clock = clock
      self.settings = settings
    end

    def settings=(settings)
      @settings = settings
      reset
    end

    def reset
      @schedule = Schedule.build(settings)
      @index = 0
      @remaining = current_phase.seconds.to_f
      @running = false
    end

    def running?
      @running
    end

    def finished?
      index >= schedule.size
    end

    def current_phase
      schedule[index]
    end

    def start
      reset if finished?
      @running = true
      @last_tick = @clock.call
    end

    def pause
      tick
      @running = false
    end

    def toggle
      running? ? pause : start
    end

    def skip
      return if finished?

      advance
      nil
    end

    def tick
      return unless running?

      now = @clock.call
      @remaining -= now - @last_tick
      @last_tick = now
      advance if @remaining <= 0
    end

    # Fraction (0.0..1.0) of the current phase that has elapsed.
    def progress
      return 1.0 if finished?

      1.0 - (remaining / current_phase.seconds)
    end

    def work_sessions_total
      schedule.count(&:work?)
    end

    private

    def advance
      finished = current_phase
      @index += 1
      if finished?
        @running = false
        @remaining = 0.0
        return [:session_finished, finished]
      end

      @remaining = current_phase.seconds.to_f
      @last_tick = @clock.call
      [:phase_changed, finished, current_phase]
    end
  end
end
