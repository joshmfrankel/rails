module Rails
  module Scripts
    # This is the default (deny-all) authorization Route constraint for the Script UI.
    # @see Rails::Application::Configuration#scripts.route_constraint_class
    class NullAuthorizationConstraint
      def matches?(request)
        false
      end
    end
  end
end
