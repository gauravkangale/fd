use std::{env, fs, io, path::Path, process::ExitCode};

// Fix both the shape and names so two runs enumerate the same paths.
fn populate(dir: &Path, state: &mut u64, depth: u32) -> io::Result<u64> {
    let sample = next(state);
    let num_files = 3 + sample % (if depth == 1 { 45 } else { 14 });
    for index in 0..num_files {
        let extension = ["rs", "md", "json", "txt"][(next(state) % 4) as usize];
        fs::write(
            dir.join(format!("file-{index:02}.{extension}")),
            b"fd fixture\n",
        )?;
    }
    let mut total = num_files;
    if depth < 4 {
        let children = if depth == 0 { 24 } else { next(state) % 5 };
        for index in 0..children {
            let child = dir.join(format!("dir-{index:02}"));
            fs::create_dir(&child)?;
            total += populate(&child, state, depth + 1)?;
        }
    }
    Ok(total)
}

fn next(state: &mut u64) -> u64 {
    // Use the upper bits of a fixed, wrapping generator for cross-platform results.
    *state = state.wrapping_mul(6364136223846793005).wrapping_add(1);
    *state >> 32
}

fn generate(root: &Path) -> io::Result<u64> {
    // Do not overwrite an existing file, folder, or symlink.
    fs::create_dir(root)?;
    populate(root, &mut 893, 0)
}

fn main() -> ExitCode {
    let args: Vec<_> = env::args_os().skip(1).collect();
    if args.len() != 1 {
        eprintln!("Usage: fd-bench-fixture NEW_DIRECTORY");
        return ExitCode::FAILURE;
    }
    match generate(Path::new(&args[0])) {
        Ok(files) => {
            println!("Wrote {files} files");
            ExitCode::SUCCESS
        }
        Err(error) => {
            eprintln!("Could not create fixture: {error}");
            ExitCode::FAILURE
        }
    }
}
