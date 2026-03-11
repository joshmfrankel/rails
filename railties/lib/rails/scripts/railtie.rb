module Rails
  module Scripts
    class Railtie < Rails::Railtie
      config.after_initialize do |app|
        app.config.scripts => { show_scripts:, route_constraint_class: }

        if show_scripts
          authorized_constraint = route_constraint_class.new

          app.routes.prepend do
            constraints authorized_constraint do
              get "/rails/scripts" => "rails/scripts#index", internal: true
              get "/rails/scripts/*path" => "rails/scripts#show", internal: true
              post "/rails/scripts/*path" => "rails/scripts#run", internal: true
            end
          end
        end
      end
    end
  end
end
