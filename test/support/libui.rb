# frozen_string_literal: true

require 'weakref'

# Minimal stand-in for the libui gem so the window code can be tested headlessly.
# It records controls that get callbacks only through weak references, mirroring
# the real gem, which keeps a callback alive only as long as its control object.
module LibUI
  UPDATE_CALLS = %i[label_set_text button_set_text window_set_title progress_bar_set_value].freeze

  class << self
    attr_reader :callback_owners, :timer_block, :updates, :texts

    def reset!
      @callback_owners = []
      @timer_block = nil
      @button_names = {}
      @clicks = {}
      @updates = Hash.new(0)
      @texts = {}
    end

    def timer(_ms, &block)
      @timer_block = block
    end

    def new_button(text)
      Object.new.tap { |button| @button_names[button.object_id] = text }
    end

    def button_on_clicked(button, &block)
      @callback_owners << WeakRef.new(button)
      @clicks[@button_names.fetch(button.object_id)] = block
    end

    def click(name)
      @clicks.fetch(name).call
    end

    def window_on_closing(window, &_block)
      @callback_owners << WeakRef.new(window)
    end

    UPDATE_CALLS.each do |name|
      define_method(name) do |control, value|
        @updates[name] += 1
        @texts[control.object_id] = value
      end
    end

    def total_updates
      @updates.values.sum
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
