# frozen_string_literal: true

require 'fiddle'
require 'rbconfig'

module Pomodoro
  # Gives the running app a proper name (menu bar) and Dock icon on macOS by calling
  # the Objective-C runtime through Fiddle. Without this, macOS shows "ruby" and a
  # generic icon. On other platforms, or if anything fails, it does nothing:
  # this is cosmetic and must never stop the timer from starting.
  module MacIntegration
    P = Fiddle::TYPE_VOIDP

    module_function

    def mac?(host_os = RbConfig::CONFIG['host_os'])
      host_os.include?('darwin')
    end

    # Must run BEFORE LibUI.init, while AppKit has not read the bundle info yet.
    def apply_app_name(name)
      return unless mac?

      info = msg(msg(objc_class('NSBundle'), 'mainBundle'), 'infoDictionary')
      return if info.null?

      # Only a mutable dictionary can be changed; setObject: on an immutable one would abort.
      mutable = msg(info, 'isKindOfClass:', objc_class('NSMutableDictionary'), ret: Fiddle::TYPE_CHAR)
      unless mutable.zero?
        msg(info, 'setObject:forKey:', nsstring(name), nsstring('CFBundleName'), ret: Fiddle::TYPE_VOID)
      end
      msg(msg(objc_class('NSProcessInfo'), 'processInfo'), 'setProcessName:', nsstring(name),
          ret: Fiddle::TYPE_VOID)
    rescue StandardError
      nil
    end

    # Must run AFTER LibUI.init, so it uses LibUI's own NSApplication instance.
    def apply_dock_icon(png_path)
      return unless mac? && File.exist?(png_path)

      image = msg(msg(objc_class('NSImage'), 'alloc'), 'initWithContentsOfFile:', nsstring(png_path))
      return if image.null?

      app = msg(objc_class('NSApplication'), 'sharedApplication')
      msg(app, 'setApplicationIconImage:', image, ret: Fiddle::TYPE_VOID)
    rescue StandardError
      nil
    end

    # Runs the block inside its own Objective-C autorelease pool, so temporary objects
    # that AppKit creates during the block are freed when it ends. Just yields off macOS.
    def with_autorelease_pool
      pool = autorelease_pool_functions
      return yield unless pool

      token = pool[:push].call
      begin
        yield
      ensure
        pool[:pop].call(token)
      end
    end

    def autorelease_pool_functions
      return @autorelease_pool_functions if defined?(@autorelease_pool_functions)

      @autorelease_pool_functions =
        if mac?
          lib = Fiddle.dlopen('/usr/lib/libobjc.A.dylib')
          {
            push: Fiddle::Function.new(lib['objc_autoreleasePoolPush'], [], P),
            pop: Fiddle::Function.new(lib['objc_autoreleasePoolPop'], [P], Fiddle::TYPE_VOID)
          }
        end
    rescue StandardError
      @autorelease_pool_functions = nil
    end

    # ---- Objective-C runtime helpers ------------------------------------------

    def runtime
      @runtime ||= begin
        Fiddle.dlopen('/System/Library/Frameworks/AppKit.framework/AppKit')
        lib = Fiddle.dlopen('/usr/lib/libobjc.A.dylib')
        {
          get_class: Fiddle::Function.new(lib['objc_getClass'], [P], P),
          selector: Fiddle::Function.new(lib['sel_registerName'], [P], P),
          msg_send: lib['objc_msgSend']
        }
      end
    end

    def objc_class(name)
      klass = runtime[:get_class].call(name)
      raise ArgumentError, "Objective-C class #{name} not found" if klass.null?

      klass
    end

    # Sends an Objective-C message. Every argument is a pointer; ret is the return type.
    def msg(receiver, selector, *args, ret: P)
      function = Fiddle::Function.new(runtime[:msg_send], [P, P] + ([P] * args.size), ret)
      function.call(receiver, runtime[:selector].call(selector), *args)
    end

    def nsstring(str)
      msg(objc_class('NSString'), 'stringWithUTF8String:', str.to_s)
    end
  end
end
