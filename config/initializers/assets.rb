# Be sure to restart your server when you modify this file.

# Version of your assets, change this if you want to expire all your assets.
Rails.application.config.assets.version = "1.0"

# Add additional assets to the asset load path.
# Rails.application.config.assets.paths << Emoji.images_path

# The parts' and widgets' CSS is the Storybook's own (ui/goldens/obelisk.css, written by its goldens
# test), served as it is rather than copied, so the two cannot drift.
Rails.application.config.assets.paths << Rails.root.join("ui/goldens")

# The Price Chart's live plot (Lightweight Charts) is the Storybook's module too, served as it is.
Rails.application.config.assets.paths << Rails.root.join("ui/src/live")
