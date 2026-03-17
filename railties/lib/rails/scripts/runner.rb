# frozen_string_literal: true

require "open3"
require "rails/scripts/cache_accessor"

module Rails
  module Scripts
    class Runner # :nodoc:
      attr_reader :script_filename, :script_run_id

      def initialize(script_filename)
        @script_filename = script_filename
        @script_run_id = SecureRandom.hex(16)
      end

      def call
        with_lock do
          started_at = Time.now
          output, errors, status = Open3.capture3(RbConfig.ruby, script_filename.to_s)
          finished_at = Time.now

          CacheAccessor.write_output_cache(
            script_run_id,
            output:,
            errors:,
            status:,
            started_at:,
            finished_at:
          )

          true
        end
      end

      private
        def with_lock
          # Return false if script is already running
          if CacheAccessor.read_script_run_lock(script_filename.to_s)
            return false
          end

          CacheAccessor.write_script_run_lock(script_filename.to_s, script_run_id)

          yield
        ensure
          CacheAccessor.delete_script_run_lock(script_filename.to_s)
        end
    end
  end
end
