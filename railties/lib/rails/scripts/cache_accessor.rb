module Rails
  module Scripts
    module CacheAccessor # :nodoc:
      CACHE_EXPIRATION = 5.minutes

      def self.read_output_cache(script_run_id)
        Rails.cache.read("rails_script.output.#{script_run_id}")
      end

      def self.write_output_cache(script_run_id, **)
        Rails.cache.write(
          "rails_script.output.#{script_run_id}",
          **,
          expires_in: CACHE_EXPIRATION
        )
      end

      def self.write_script_run_lock(script_filename, script_run_id)
        Rails.cache.write(
          "rails_script.lock.#{script_filename}",
          script_run_id,
          expires_in: CACHE_EXPIRATION
        )
      end

      def self.read_script_run_lock(script_filename)
        Rails.cache.read("rails_script.lock.#{script_filename}")
      end

      def self.delete_script_run_lock(script_filename)
        Rails.cache.delete("rails_script.lock.#{script_filename}")
      end
    end
  end
end
