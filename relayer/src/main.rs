mod lightwalletd;
mod persistence;
mod prover;
mod settings;
mod starknet;
mod watcher;

use anyhow::Result;
use clap::{Parser, Subcommand};
use tracing_subscriber::{fmt, EnvFilter};

#[derive(Parser, Debug)]
#[command(author, version, about = "Sapling Sentinel relayer")]
struct Cli {
    /// Path to configuration file
    #[arg(short, long, default_value = "config/relayer.toml")]
    config: String,

    #[command(subcommand)]
    command: Commands,
}

#[derive(Subcommand, Debug)]
enum Commands {
    /// Run the relayer loop
    Run,
    /// Print the currently tracked height/root from Starknet
    Status,
}

#[tokio::main]
async fn main() -> Result<()> {
    fmt()
        .with_env_filter(EnvFilter::from_default_env())
        .with_target(false)
        .init();

    let cli = Cli::parse();
    let settings = settings::Settings::load(cli.config)?;

    match cli.command {
        Commands::Run => watcher::run(settings).await?,
        Commands::Status => watcher::status(settings).await?,
    }

    Ok(())
}
