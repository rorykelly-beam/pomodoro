# frozen_string_literal: true

require 'rbconfig'

module Pomodoro
  # Plays a sound and shows a system notification when a phase ends.
  module Notifier
    module_function

    def notify(message)
      command = command_for(message)
      if command
        pid = Process.spawn(*command, out: File::NULL, err: File::NULL)
        Process.detach(pid)
      else
        $stdout.print("\a")
      end
    rescue SystemCallError
      $stdout.print("\a")
    end

    def command_for(message, host_os: RbConfig::CONFIG['host_os'])
      case host_os
      when /darwin/
        script = "display notification #{message.to_s.dump} with title \"Pomodoro\" sound name \"Glass\""
        ['osascript', '-e', script]
      when /linux/
        ['notify-send', 'Pomodoro', message.to_s]
      end
    end
  end
end
