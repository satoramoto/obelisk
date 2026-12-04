// The exchange keys, from the macOS Keychain (docs/desktop.md, "The keys").
//
// Rails reads its keys from environment variables (config/accounts.env, Account::Coinbase,
// Account::Kraken). In a terminal `op run` fills them from 1Password; in the app, the shell fills them
// from the login keychain, under the service "Obelisk" with the variable's name as the account:
//
//   security add-generic-password -U -s Obelisk -a COINBASE_KEY -w "$(op read 'op://…')"
//
// A key that is not there is left out, and Rails skips that exchange, as it does today.

/// The Keychain service every Obelisk key is kept under.
const SERVICE: &str = "Obelisk";

/// The variables Rails reads a key from, each a Keychain account under SERVICE.
const NAMES: [&str; 3] = ["COINBASE_KEY", "KRAKEN_API_KEY", "KRAKEN_PRIVATE_KEY"];

/// Each key the Keychain holds, as (variable, value).
pub fn from_keychain() -> Vec<(String, String)> {
    NAMES
        .iter()
        .filter_map(|name| {
            let value = keyring::Entry::new(SERVICE, name)
                .ok()?
                .get_password()
                .ok()?;
            Some(((*name).to_owned(), value))
        })
        .collect()
}
