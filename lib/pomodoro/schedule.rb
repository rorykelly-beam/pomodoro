# frozen_string_literal: true

module Pomodoro
  PHASE_LABELS = { work: 'Focus', short_break: 'Short break', long_break: 'Long break' }.freeze

  # One timed block of the session: work, short break or long break.
  Phase = Struct.new(:kind, :seconds, :cycle, :work_index, keyword_init: true) do
    def label
      PHASE_LABELS.fetch(kind)
    end

    def work?
      kind == :work
    end
  end

  # Builds the ordered list of phases for a whole session.
  #
  # With 3 short breaks and 1 long break:
  #   work, short, work, short, work, short, work, long
  module Schedule
    module_function

    def build(settings)
      work = settings.work_minutes * 60
      short = settings.short_break_minutes * 60
      long = settings.long_break_minutes * 60

      (1..settings.long_breaks).flat_map do |cycle|
        phases = (1..settings.short_breaks).flat_map do |i|
          [Phase.new(kind: :work, seconds: work, cycle: cycle, work_index: i),
           Phase.new(kind: :short_break, seconds: short, cycle: cycle, work_index: i)]
        end
        last = settings.short_breaks + 1
        phases + [Phase.new(kind: :work, seconds: work, cycle: cycle, work_index: last),
                  Phase.new(kind: :long_break, seconds: long, cycle: cycle, work_index: last)]
      end
    end
  end
end
