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

#[derive(Clone, Copy)]
enum Profile {
    Mixed,
    Wide,
    Deep,
}

impl Profile {
    fn parse(name: &std::ffi::OsStr) -> Option<Self> {
        match name.to_str()? {
            "mixed" => Some(Self::Mixed),
            "wide" => Some(Self::Wide),
            "deep" => Some(Self::Deep),
            _ => None,
        }
    }
}

fn populate_uniformly(root: &Path, groups: u32, levels: u32) -> io::Result<u64> {
    const FILES_PER_DIRECTORY: u32 = 10;
    for group in 0..groups {
        let mut current = root.to_owned();
        for level in 0..levels {
            current.push(format!("dir-{group:03}-{level}"));
            fs::create_dir(&current)?;
            for index in 0..FILES_PER_DIRECTORY {
                fs::write(
                    current.join(format!("file-{index:02}.txt")),
                    b"fd fixture\n",
                )?;
            }
        }
    }
    Ok(u64::from(groups * levels * FILES_PER_DIRECTORY))
}

fn generate(root: &Path, profile: Profile) -> io::Result<u64> {
    // Do not overwrite an existing file, folder, or symlink.
    fs::create_dir(root)?;
    match profile {
        Profile::Mixed => populate(root, &mut 893, 0),
        Profile::Wide => populate_uniformly(root, 365, 1),
        Profile::Deep => populate_uniformly(root, 73, 5),
    }
}

fn main() -> ExitCode {
    let args: Vec<_> = env::args_os().skip(1).collect();
    let (root, profile) = match args.as_slice() {
        [root] => (root, Some(Profile::Mixed)),
        [root, name] => (root, Profile::parse(name)),
        _ => return usage(),
    };
    let Some(profile) = profile else {
        return usage();
    };
    match generate(Path::new(root), profile) {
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

fn usage() -> ExitCode {
    eprintln!("Usage: fd-bench-fixture NEW_DIRECTORY [mixed|wide|deep]");
    ExitCode::FAILURE
}
