# File with boot selection
STAGE = Configuration["stage"]
SELECTIONS = "/run/boot/selection.json"
COUNTDOWN_FILE = "/run/boot/countdown"

# Keys that cancel an auto-boot countdown. Recovery keys plus the keys
# a user fiddling at boot most likely reaches for.
CANCEL_KEYS = Hal::Recovery::KEYS + [
  :KEY_ENTER,
  :KEY_POWER,
]

# Runs and prints a command. Probably.
def run(*cmd)
  $stderr.puts " $ " + cmd.join(" ")
  system(*cmd) unless LVGL::Introspection.simulator?
end

module BootGUI
  class MainWindow < LVGUI::BaseWindow
    include LVGUI::ButtonPalette

    def initialize()
      super()

      # An explanatory label
      LVGL::LVLabel.new(@container).tap do |label|
        label.set_long_mode(LVGL::LABEL_LONG::BREAK)
        label.set_text(%Q{Your device booted in recovery mode.})
        label.set_align(LVGL::LABEL_ALIGN::CENTER)
        label.set_width(@container.get_width_fit)
      end

      # Our buttons palette!
      add_button("Generations  #{LVGL::Symbols::RIGHT}", style: :primary) do
        GenerationsWindow.instance.present
      end
      add_buttons([
        *(Hal::RebootModes.options),
      ])
      add_button("Power off") do
        run("poweroff")
      end
    end

    def on_initialization_finished()
      @header_bar.refresh_sizes()
    end

    def on_header_init()
      @header_bar = MobileNixOS::EnhancedHeaderBar.new(@screen)
      @header_bar.set_label("Recovery")
    end
  end

  # Shows the list of generations to boot into.
  class GenerationsWindow < LVGUI::BaseWindow
    include LVGUI::BaseUIElements
    include LVGUI::ButtonPalette
    include LVGUI::Window::WithBackButton
    goes_back_to ->() { MainWindow.instance }

    def update_switch_label()
      if use_generation_kernel?
        @use_generation_kernel.set_description("Use kexec with the generation kernel")
      else
        @use_generation_kernel.set_description("Continue directly to stage-2")
      end
    end

    # Starts the auto-boot countdown: the default generation boots when
    # it expires. Any button press (flagged by the UI) or held key
    # cancels it, leaving the menu up for manual selection.
    def start_countdown(seconds)
      @countdown_deadline = Time.now + seconds
      @last_key_poll = Time.now - 1

      @countdown_label = LVGL::LVLabel.new(@container)
      @countdown_label.set_long_mode(LVGL::LABEL_LONG::BREAK)
      @countdown_label.set_align(LVGL::LABEL_ALIGN::CENTER)
      @countdown_label.set_width(@container.get_width_fit)
      @countdown_label.set_text("")

      # Window setup itself fires UI events (e.g. the kernel toggle
      # being set to its initial state). Those are not the user.
      $boot_menu_interrupted = false
    end

    # One countdown step. Returns true when the countdown is over:
    # either the choice was made (this exits) or the user interrupted.
    def countdown_tick()
      if $boot_menu_interrupted
        @countdown_label.set_text("")
        return true
      end

      now = Time.now
      if now - @last_key_poll > 0.25
        @last_key_poll = now
        if ::Evdev.keys_held(CANCEL_KEYS)
          @countdown_label.set_text("")
          return true
        end
      end

      remaining = (@countdown_deadline - now).ceil
      if remaining <= 0
        choose_default()
      else
        @countdown_label.set_text("Booting NixOS - Default in #{remaining}s (any key cancels)")
      end
      false
    end

    # Boots the default generation: the same choice the "$default"
    # button makes, and what a silent boot would have booted.
    def choose_default()
      File.open("/run/boot/choice", "w") do |file|
        file.write({
          generation: "$default",
          use_generation_kernel: use_generation_kernel?,
        }.to_json())
      end

      # Put back the console on the framebuffer
      VTConsole.map_console(1)
      exit 0
    end

    def use_generation_kernel?()
      return false unless STAGE == 0
      @use_generation_kernel.get_state()
    end

    def initialize()
      super()

      if STAGE == 0
        # Add a toggle switch
        @use_generation_kernel = add_switch(
          "Boot using generation kernel",
          initial: true,
        ) do |new_state|
          update_switch_label()
        end

        update_switch_label()
      end

      if File.exist?(::SELECTIONS)
        # Assume the first is primary
        first = true
        JSON.parse(File.read(::SELECTIONS)).each do |selection|
          add_button(selection["name"], style: (if first then :primary else nil end)) do
            File.open("/run/boot/choice", "w") do |file|
              file.write({
                generation: selection["id"],
                use_generation_kernel: use_generation_kernel?,
              }.to_json())
            end

            # Put back the console on the framebuffer
            VTConsole.map_console(1)
            exit 0
          end

          first = false
        end
      else
        LVGL::LVLabel.new(@container).tap do |label|
          text = "No generations could be found.\n\n"

          if LVGL::Introspection.simulator?
            text += "This is normal in the simulator."
          else
            text += "This is anormal, and may be a sign of things being wrong."
          end

          label.set_long_mode(LVGL::LABEL_LONG::BREAK)
          label.set_text(text)
          label.set_align(LVGL::LABEL_ALIGN::CENTER)
          label.set_width(@container.get_width_fit)
        end
      end
    end
  end
end

# We need to start somewhere...
# With a countdown file (written by stage-1 when the boot menu timeout
# is set), land straight in the generations list and auto-boot the
# default generation unless the user interrupts.
#
# The countdown must never kill the boot: on any error, record it for
# later (/run survives into stage-2) and fall back to the manual menu.
def record_countdown_error(e)
  File.open("/run/boot/countdown-error", "w") do |file|
    file.write("#{e.inspect}\n#{(e.backtrace || []).join("\n")}\n")
  end
end

begin
  if File.exist?(COUNTDOWN_FILE) && (countdown = File.read(COUNTDOWN_FILE).to_i) > 0
    window = BootGUI::GenerationsWindow.instance
    window.present
    window.start_countdown(countdown)
    LVGUI.main_loop do
      begin
        break if window.countdown_tick()
      rescue => e
        record_countdown_error(e)
        break
      end
    end
    # Interrupted or failed: fall through to the manual menu loop below.
  else
    BootGUI::MainWindow.instance.present
  end
rescue => e
  record_countdown_error(e)
  # Make sure *something* interactive is up.
  BootGUI::MainWindow.instance.present
end

# And keep the GUI active.
LVGUI.main_loop
