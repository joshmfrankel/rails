require "isolation/abstract_unit"
require "rack/test"
require "base64"
require "rails-dom-testing"
require "rails/scripts/cache_accessor"

class DummyAuthorizedScriptsConstraint
  def matches?(request)
    true
  end
end

class DummyUnauthorizedScriptsConstraint
  def matches?(request)
    false
  end
end

module ApplicationTests
  class ScriptsTest < ActiveSupport::TestCase
    include ActiveSupport::Testing::Isolation
    include Rack::Test::Methods
    include ERB::Util
    include Rails::Dom::Testing::Assertions

    def setup
      build_app
    end

    def teardown
      teardown_app
    end

    test "GET#index on /rails/scripts returns 404 for unauthorized constraint by default" do
      app("development")

      get "/rails/scripts"

      assert_equal 404, last_response.status
    end

    test "GET#index on /rails/scripts returns 404 for unauthorized constraint" do
      add_to_config "config.scripts.route_constraint_class = DummyUnauthorizedScriptsConstraint"

      app("development")

      get "/rails/scripts"

      assert_equal 404, last_response.status
    end

    test "GET#index on /rails/scripts returns 404 for authorized constraint when show_scripts is false" do
      add_to_config "config.scripts.route_constraint_class = DummyAuthorizedScriptsConstraint"
      add_to_config "config.scripts.show_scripts = false"

      app("development")

      get "/rails/scripts"

      assert_equal 404, last_response.status
    end

    test "GET#index on /rails/scripts returns 200 for authorized constraint" do
      add_to_config "config.scripts.route_constraint_class = DummyAuthorizedScriptsConstraint"

      app("development")

      get "/rails/scripts"

      assert_equal 200, last_response.status
    end

    test "GET#index on /rails/scripts renders empty state for authorized constraint" do
      add_to_config "config.scripts.route_constraint_class = DummyAuthorizedScriptsConstraint"

      app("development")

      get "/rails/scripts"

      assert_match "You have not defined any scripts.", last_response.body
    end

    test "GET#index on /rails/scripts renders Ruby scripts for authorized constraint" do
      add_to_config "config.scripts.route_constraint_class = DummyAuthorizedScriptsConstraint"

      app_file "script/foo.rb", "puts 'FOO'"
      app_file "script/foo/bar/baz.rb", "puts 'FOO'"
      app_file "script/foo/invalid.txt", "Invalid script"
      app_file "script/not/a/script.md", "# Documentation"

      app("development")

      get "/rails/scripts"

      assert_select "h1", text: "Scripts (#{Rails.application.name})"
      assert_select "a", text: "foo/bar/baz.rb", href: "/rails/scripts/foo/bar/baz"
      assert_select "a", text: "foo.rb", href: "/rails/scripts/foo"

      refute_select "a", text: "foo/invalid", href: "/rails/scripts/foo/invalid"
      refute_select "a", text: "not/a/script.md", href: "/rails/scripts/not/a/script"
    end

    test "GET#show on /rails/scripts/:path returns 404 for unauthorized constraint" do
      add_to_config "config.scripts.route_constraint_class = DummyUnauthorizedScriptsConstraint"

      app("development")

      get "/rails/scripts/foo"

      assert_equal 404, last_response.status
    end

    test "GET#show on /rails/scripts/:path redirects to index when script is not found" do
      add_to_config "config.scripts.route_constraint_class = DummyAuthorizedScriptsConstraint"

      app("development")

      get "/rails/scripts/foo"

      assert_equal 302, last_response.status
      assert_equal "http://example.org/rails/scripts", last_response.location

      follow_redirect!

      assert_select "h1", text: "Scripts (#{Rails.application.name})"
      assert_match "Script not found", last_response.body
    end

    test "GET#show on /rails/scripts/:path renders valid script" do
      add_to_config "config.scripts.route_constraint_class = DummyAuthorizedScriptsConstraint"

      app_file "script/foo.rb", "puts 'FOO'"

      app("development")

      get "/rails/scripts/foo"

      assert_select "h1", text: "Script: foo.rb"
      assert_select "form[action='/rails/scripts/foo']"
    end

    test "GET#show on /rails/scripts/:path renders valid page for nested scripts" do
      add_to_config "config.scripts.route_constraint_class = DummyAuthorizedScriptsConstraint"

      app_file "script/foo/yolo.rb", "puts 'YOLO'"

      app("development")

      get "/rails/scripts/foo/yolo"

      assert_select "h1", text: "Script: foo/yolo.rb"
      assert_select "form[action='/rails/scripts/foo/yolo']"
    end

    test "GET#show on /rails/scripts/:path renders locked state when script is already running" do
      add_to_config "config.scripts.route_constraint_class = DummyAuthorizedScriptsConstraint"

      app_file "script/foo.rb", "puts 'FOO'"

      app("development")

      script_filename = Rails.root.join("script/foo.rb")
      current_script_run_id = "1234567890"
      Rails::Scripts::CacheAccessor.write_script_run_lock(script_filename.to_s, current_script_run_id)

      get "/rails/scripts/foo"

      assert_select "h1", text: "Script: foo.rb"
      assert_select "form[action='/rails/scripts/foo']"
      assert_select "a[href='/rails/scripts/foo?script_run_id=#{current_script_run_id}']", text: "Locked by script run (script_run_id: #{current_script_run_id})"
      assert_select "button[disabled='disabled']", text: "Running..."

      Rails::Scripts::CacheAccessor.delete_script_run_lock(script_filename.to_s)
    end

    test "POST#run on /rails/scripts/:path returns 404 when unauthorized" do
      add_to_config "config.scripts.route_constraint_class = DummyUnauthorizedScriptsConstraint"

      app("development")

      post "/rails/scripts/foo"

      assert_equal 404, last_response.status
    end

    test "POST#run on /rails/scripts/:path returns 404 when show_scripts is false" do
      add_to_config "config.scripts.route_constraint_class = DummyAuthorizedScriptsConstraint"
      add_to_config "config.scripts.show_scripts = false"

      app("development")

      post "/rails/scripts/foo"

      assert_equal 404, last_response.status
    end

    test "POST#run on /rails/scripts/:path redirects to index when script is not found" do
      add_to_config "config.scripts.route_constraint_class = DummyAuthorizedScriptsConstraint"

      app("development")

      post "/rails/scripts/foo"

      assert_equal 302, last_response.status

      follow_redirect!

      assert_match "Script not found", last_response.body
    end

    test "POST#run on /rails/scripts/:path runs script and redirects to show with script_run_id" do
      add_to_config "config.scripts.route_constraint_class = DummyAuthorizedScriptsConstraint"

      app_file "script/foo.rb", "puts 'FOO'"

      app("development")

      current_time = Time.parse("2026-03-11 12:00:00")
      current_script_run_id = "1234567890"
      travel_to(current_time) do
        SecureRandom.stub(:hex, current_script_run_id) do
          post "/rails/scripts/foo"

          assert_equal 302, last_response.status
          assert_equal "http://example.org/rails/scripts/foo?script_run_id=#{current_script_run_id}", last_response.location

          follow_redirect!

          assert_select "h1", text: "Script: foo.rb"
          assert_select "div.script-output", text: /Output FOO Metadata Started at: #{current_time.strftime("%Y-%m-%d %H:%M:%S %z")} Finished at: #{current_time.strftime("%Y-%m-%d %H:%M:%S %z")} Duration:.* seconds Status:.*/
        end
      end
    end

    test "POST#run on /rails/scripts/:path redirects to show with alert when script is already running" do
      add_to_config "config.scripts.route_constraint_class = DummyAuthorizedScriptsConstraint"

      app_file "script/foo.rb", "puts 'FOO'"

      app("development")

      current_time = Time.parse("2026-03-11 12:00:00")
      current_script_run_id = "1234567890"
      script_filename = Rails.root.join("script/foo.rb")
      Rails::Scripts::CacheAccessor.write_script_run_lock(script_filename.to_s, current_script_run_id)
      travel_to(current_time) do
        SecureRandom.stub(:hex, current_script_run_id) do
          post "/rails/scripts/foo"

          assert_equal 302, last_response.status
          assert_equal "http://example.org/rails/scripts/foo?script_run_id=#{current_script_run_id}", last_response.location

          follow_redirect!

          assert_select "h1", text: "Script: foo.rb"
          assert_match "Script is already running", last_response.body
        end
      end
      Rails::Scripts::CacheAccessor.delete_script_run_lock(script_filename)
    end

    test "POST#run on /rails/scripts/:path runs script and redirects to show with errors" do
      add_to_config "config.scripts.route_constraint_class = DummyAuthorizedScriptsConstraint"

      app_file "script/foo.rb", "raise StandardError, 'Invalid script'"

      app("development")

      current_time = Time.parse("2026-03-11 12:00:00")
      current_script_run_id = "1234567890"
      travel_to(current_time) do
        SecureRandom.stub(:hex, current_script_run_id) do
          post "/rails/scripts/foo"

          assert_equal 302, last_response.status
          assert_equal "http://example.org/rails/scripts/foo?script_run_id=#{current_script_run_id}", last_response.location

          follow_redirect!

          assert_select "h1", text: "Script: foo.rb"
          assert_select "div.script-output", text: /Output Errors .*: Invalid script \(StandardError\)/
        end
      end
    end

    private
      def document_root_element
        Nokogiri::HTML5.parse(last_response.body)
      end
  end
end
