local typedefs = require "kong.db.schema.typedefs"

return {
  name = "shield-check",
  fields = {
    { consumer = typedefs.no_consumer },
    { config = {
        type   = "record",
        fields = {
          { shield_url      = { type = "string",  required = true } },
          { connect_timeout = { type = "number",  default = 45   } },
          { fail_closed     = { type = "boolean", default = true } },
        },
    }},
  },
}
