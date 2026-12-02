# TimescaleDB's hypertables, compression and continuous aggregates are not in db/schema.rb (Timescale),
# so every schema load on PostgreSQL puts them back: `db:prepare`, `db:schema:load`, `db:test:prepare`
# and the parallel test databases all load the schema through DatabaseTasks.load_schema.
module TimescaleAfterSchemaLoad
  def load_schema(db_config, *)
    super.tap do
      if db_config.name == "primary" && db_config.adapter == "postgresql"
        migration_connection_pool.with_connection { |connection| Timescale.setup!(connection) }
      end
    end
  end
end

ActiveSupport.on_load(:active_record) do
  require "active_record/tasks/database_tasks"
  ActiveRecord::Tasks::DatabaseTasks.singleton_class.prepend(TimescaleAfterSchemaLoad)
end
