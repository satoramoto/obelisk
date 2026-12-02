namespace :catalog do
  desc "Read each exchange's list of markets now and save it for the pair browser (Catalog)"
  task refresh: :environment do
    Catalog.new.refresh!.each { |exchange, result| puts "#{exchange}: #{result}" }
  end
end
