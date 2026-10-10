class TimeOffsetLogger < Logger::Formatter
  # Time at which the program was started.
  # Ideally we'd prefer kernel uptime, but it seems we're slightly off with it
  # when running the app and getting it through clock_gettime
  #
  # D, [2020-10-22T02:47:21.591014//1.0889 #1] DEBUG -- : Tasks::Proc created...                                                                         
  # [    1.179064] random: fast init done                                                                                                                
  # D, [2020-10-22T02:47:21.591048//1.0889 #1] DEBUG -- : Tasks::Splash created...                                                                       
  #
  # So rather than having *weird* time comparatively to the kernel, we're
  # doing our own time-keeping.
  OFFSET = Time.now

  private

  # Formats using the parent's format, with the offset since boot.
  def format_datetime(t)
    "#{super(t)}//#{"%.4f" % (t-OFFSET)}"
  end
end

LOG_LEVEL =
  if Configuration["log"]
    level = Configuration["log"]["level"]
    if level
      LOG_LEVEL = Logger.const_get(level.to_sym)
    end
  else
    Logger::INFO
  end

# Copies every line to /dev/kmsg, so init's own log reaches dmesg, and
# through it the journal, ramoops dumps and the stage-0 pre-kexec
# snapshot. STDOUT alone is only the console, which nothing records.
class KmsgTee
  KMSG = "/dev/kmsg"

  def initialize(io)
    @io = io
    @kmsg = nil
    @kmsg_failed = false
    @unlimited = false
  end

  def write(message)
    @io.write(message)
    write_kmsg(message)
  end

  def close()
    @io.close
  end

  private

  def write_kmsg(message)
    return if @kmsg_failed
    # The kernel limits userspace kmsg writes to bursts of 10 lines,
    # which drops most of a boot's log. Needs /proc, mounted after us.
    unless @unlimited
      begin
        File.write("/proc/sys/kernel/printk_devkmsg", "on\n")
        @unlimited = true
      rescue
      end
    end
    # devtmpfs is mounted after the logger starts.
    return unless @kmsg || File.exist?(KMSG)
    @kmsg ||= File.open(KMSG, "w")
    @kmsg.write("<6>mobile-nixos-init: #{message}")
  rescue
    @kmsg_failed = true
  end
end

$logger = Logger.new(KmsgTee.new(STDOUT), level: LOG_LEVEL, formatter: TimeOffsetLogger.new)
$logger.debug("Logger initialized... (#{LOG_LEVEL})")

def log(*args, level: :info)
  $logger.send(level, *args)
end
