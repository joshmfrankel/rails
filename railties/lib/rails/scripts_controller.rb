# frozen_string_literal: true

require "rails/application_controller"
require "rails/scripts/runner"

class Rails::ScriptsController < Rails::ApplicationController # :nodoc:
  RAILS_SCRIPT_OUTPUT_EXPIRATION = 5.minutes

  helper_method :script_filename

  def index
    @page_title = "Scripts (#{Rails.application.name})"
    @available_scripts = build_available_scripts
  end

  def show
    if script_exists?
      @page_title = "Script: #{current_script[:filename]}"
      @current_script = current_script
      @locked = Rails::Scripts::CacheAccessor.read_script_run_lock(script_filename)

      if params[:script_run_id].present?
        @script_run = Rails::Scripts::CacheAccessor.read_output_cache(params[:script_run_id])
      end
    else
      redirect_to rails_scripts_path, alert: "Script not found"
    end
  end

  def run
    if script_exists?
      runner = Rails::Scripts::Runner.new(script_filename)

      if runner.call
        redirect_to current_script[:route] + "?script_run_id=#{runner.script_run_id}"
      else
        redirect_to current_script[:route] + "?script_run_id=#{runner.script_run_id}", alert: "Script is already running"
      end
    else
      redirect_to rails_scripts_path, alert: "Script not found"
    end
  end

  private
    def current_script
      @current_script ||= build_available_scripts.find { |script| script[:filename] == params[:path] + ".rb" }
    end

    def script_filename
      Rails.root.join("script/#{current_script[:filename]}")
    end

    def script_exists?
      return false if current_script.nil?

      File.exist?(script_filename)
    end

    def build_available_scripts
      Dir.glob("**/*.rb", base: Rails.root.join("script")).map do |filename|
        {
          route: rails_scripts_path + "/" + filename.sub(".rb", ""),
          filename:
        }
      end
    end
end
