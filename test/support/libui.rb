# frozen_string_literal: true

require 'weakref'

# Minimal stand-in for the libui gem so the window code can be tested headlessly.
# It records controls that get callbacks only through weak references, mirroring
# the real gem, which keeps a callback alive only as long as its control object.
module LibUI
  class << self
    attr_reader :callback_owners, :timer_block

    def reset!
      @callback_owners = []
      @timer_block = nil
    end

    def timer(_ms, &block)
      @timer_block = block
    end

    def button_on_clicked(button, &_block)
      @callback_owners << WeakRef.new(button)
    end

    def window_on_closing(window, &_block)
      @callback_owners << WeakRef.new(window)
    end

    def spinbox_value(_spinbox)
      1
    end

    def method_missing(_name, *_args)
      Object.new
    end

    def respond_to_missing?(*)
      true
    end
  end

  reset!
end
