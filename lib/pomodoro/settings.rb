# frozen_string_literal: true

require 'json'

module Pomodoro
  # User-configurable timer settings, persisted as JSON in the home directory.
  class Settings
    FIELDS = {
      work_minutes: { label: 'Work time (min)', default: 25, min: 1, max: 240 },
      short_break_minutes: { label: 'Short break (min)', default: 5, min: 1, max: 120 },
      long_break_minutes: { label: 'Long break (min)', default: 15, min: 1, max: 240 },
      short_breaks: { label: 'Short breaks before long break', default: 3, min: 0, max: 20 },
      long_breaks: { label: 'Number of long breaks', default: 1, min: 1, max: 20 }
    }.freeze

    DEFAULT_PATH = File.join(Dir.home, '.pomodoro_settings.json')

    attr_reader(*FIELDS.keys)

    def initialize(**values)
      unknown = values.keys - FIELDS.keys
      raise ArgumentError, "Unknown setting(s): #{unknown.join(', ')}" unless unknown.empty?

      FIELDS.each do |key, spec|
        instance_variable_set("@#{key}", Integer(values.fetch(key, spec[:default])))
      end
      validate!
    end

    def self.load(path = DEFAULT_PATH)
      data = JSON.parse(File.read(path), symbolize_names: true)
      new(**data.slice(*FIELDS.keys).transform_values { |v| v.to_f.round })
    rescue StandardError
      new
    end

    def save(path = DEFAULT_PATH)
      File.write(path, JSON.pretty_generate(to_h))
    rescue SystemCallError
      nil
    end

    def to_h
      FIELDS.keys.to_h { |key| [key, public_send(key)] }
    end

    def ==(other)
      other.is_a?(Settings) && other.to_h == to_h
    end

    private

    def validate!
      FIELDS.each do |key, spec|
        value = public_send(key)
        next if value.between?(spec[:min], spec[:max])

        raise ArgumentError, "#{spec[:label]} must be between #{spec[:min]} and #{spec[:max]}"
      end
    end
  end
end
