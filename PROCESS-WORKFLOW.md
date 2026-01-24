# Astrophotography Data Processing Workflow

## Overview

This project provides a comprehensive workflow for processing and managing astrophotography data captured using NINA (Nighttime Imaging 'N' Astronomy). The system handles the complete pipeline from raw captured images through organization, quality control, calibration frame management, database tracking, and reporting.

The workflow is organized into stages using lexicographically ordered batch files with numeric prefixes (0-5), allowing for sequential execution and clear process boundaries. The core processing logic is implemented in Python scripts within the `scripts/` subdirectory, while batch files orchestrate the workflow.

**⚠️ Important**: This workspace contains a **copy** of the data and databases. The `schedulerdb.sqlite` database is located in `%LocalAppData%/NINA/SchedulerPlugin/` and serves as **reference data only** - it should not be modified during refactoring work.

## Technical Environment

- **Operating System**: Windows 11
- **Python Version**: 3.14
- **Primary Tools**: 
  - NINA (image capture)
  - PixInsight (image processing)
  - SQLite (database management)
  - ASTAP (plate solving)

## Database Architecture

### Databases

#### 1. `astrophotography.sqlite` (Custom Database)
- **Location**: Workspace root (copy) / `%DROPBOX%/Family Room/Astrophotography/Data/astrophotography.sqlite` (live)
- **Purpose**: Custom database dedicated to tracking all astrophotography data
- **Modification Policy**: Full control - can be modified as needed
- **Schema**: Managed by `database-create.py` script

#### 2. `schedulerdb.sqlite` (NINA Plugin Database)
- **Location**: `%LocalAppData%/NINA/SchedulerPlugin/schedulerdb.sqlite` (live reference)
- **Purpose**: Managed by NINA Scheduler Plugin for target planning and exposure management
- **Modification Policy**: **Reference only** - backwards compatible additive changes only
- **Constraint**: Must not modify underlying tables in ways that would break the plugin
- **Note**: Some scripts perform backwards-compatible enhancements (e.g., updating accepted counts)

---

## Stage 0: Database Connection Helpers

**Purpose**: Quick access to SQLite databases for debugging and manual inspection.

### Files

- **`0a. CONNECT sqlite-astrophotography.bat`**: Opens SQLite CLI for the astrophotography database
- **`0b. CONNECT sqlite-schedulerdb.bat`**: Opens SQLite CLI for the scheduler database (reference)

**Usage**: Run only when debugging or inspecting database contents manually.

---

## Stage 1: Initial Setup and Configuration

**Purpose**: One-time setup tasks that are run when creating new profiles or significantly modifying rig configurations.

### Files

#### `1a. extract profile configurations.bat`
- **Purpose**: Extracts NINA profile configurations to `database-config.json`
- **Usage**: Run when creating a new profile or when profile configuration changes
- **Status**: Currently functional but may need refinement
- **Output**: `database-config.json` (configuration file)

#### `1b. UPSERT db astrophotography create with profiles.bat`
- **Purpose**: Creates the astrophotography database, prepares core tables, and populates with all profiles
- **Behavior**: Idempotent (UPSERT) - safe to run multiple times without destructive effects
- **Usage**: 
  - Initial database setup
  - When creating a new profile
  - When significantly changing an existing rig configuration
- **Scripts**: 
  - `database-create.py` - Creates/updates database schema
  - `location.py` - Populates location data

**Note**: These setup scripts are typically run only when:
- Debugging database issues
- Creating a new profile
- Preparing a new rig or significantly changing an existing rig configuration

---

## Stage 2: Main Data Processing Workflow

**Purpose**: Core workflow for processing captured imaging data. This is the most frequently used stage.

### Processing Flow

```
Raw Capture → Move & Organize → Quality Control (Cull) → Manual Review → 
Calibration Frame Management → Database Update → Reporting → Sky Maps → Backup
```

### Files

#### `2a. PREPARE move and cull.bat`
**Purpose**: Primary data ingestion and quality control

**Process**:
1. **Move**: Copies data from raw directory (captured by NINA)
   - Reads FITS headers from all files
   - Moves files to destination directories based on header metadata
   - Handles key-value pairs in file paths and filenames
   - FITS header reading and file path parsing logic encapsulated in `common.py` script

2. **Cull**: Quality control filtering
   - Removes images based on quality metrics (HFR, RMS, star count)
   - Currently uses RMS-based rejection (100% auto-reject for RMS > 2)
   - HFR-based rejection with configurable auto-accept percentages
   - Per-rig configuration (C8E@f10, SQA55, etc.)

**Current Issues**:
- **Key-Value Pair Preservation**: One rig cannot populate all desired headers in FITS files, requiring key-value pairs encoded in directory paths. These need to either:
  - Be inserted into FITS headers (modifies file, slight risk)
  - Be preserved when creating destination directories (cleaner, consistent with dataset)
- **Refactoring Need**: On move, preserve key-value pairs that are not in an excluded set (some may already be persisted as part of the path)

**Future Enhancements**:
- **Median Value Analysis**: Consider implementing median value comparison for images within a dataset (rig + camera + optics + filter + date) to detect cloud-induced deviations beyond star quality issues (currently captured by RMS)

**Scripts**: 
- `prepare-raw.py` - Handles file movement and organization
- `cull.py` - Quality control filtering
- `common.py` - Shared FITS header reading and file path logic

#### `2b. INSERT key-value pairs into FITS headers.bat` (To be created)
**Purpose**: Insert non-standard key-value pairs from file paths into FITS files

**Process**:
- Scans FITS files for key-value pairs encoded in directory paths/filenames
- Inserts these key-value pairs as FITS header keywords
- Required prerequisite before master calibration frame creation (step `2d`)
- Can be run retroactively on existing datasets

**Status**: **To be implemented** - Requires careful testing due to file modification risk. Should be a distinct, reusable script that can process any root directory, enabling retroactive cleanup of older datasets.

**Note**: This step is necessary because the master flat/dark/bias creation process (via PixInsight WBPP) does not preserve key-value pairs from file paths. File-based key-value encoding is acceptable for organization, but must be embedded in FITS headers before calibration processing.

#### `2c. MANUAL blink all the FLATS.txt` / `2c. MANUAL blink all the LIGHTS.txt`
**Purpose**: Reminder files for manual visual inspection using PixInsight's Blink tool

**Process**: 
- Visual inspection of flats and lights to identify and remove problematic frames
- Manual deletion of unwanted files and datasets

**Future Enhancement**:
- **Automated Calibration Frame Generation**: After blinking flats, automate the creation of master calibration frames using PixInsight CLI. This would require extensive testing and nuance, but is technically feasible. Would integrate with the deletion step (`2f`) to create a fully automated calibration workflow.

#### `2d. PREPARE copy bias, darks and flats.bat`
**Purpose**: Manages calibration frame library and distribution

**Current Behavior** (needs refactoring):
Uses the same copy function to perform four distinct operations:
1. Copy bias frames to bias library (`_Bias Library`)
2. Copy darks to dark library (`_Dark Library`)
3. Copy flats to flat library (`_Flat Stash`)
4. Copy darks and flats from libraries into light directories (matching by properties)

**Enhancements Needed**:
- **Break up functionality**: Separate the four operations for clarity
- **Missing Flat Handling**: Support cases where flats for a particular night (date keyword) don't exist:
  - Option 1: Pick flats from a previous night
  - Option 2: Skip copying flats and report missing flats
  - Option 3: Copy flats from a future night (may require separate script)
- **Current State**: All missing flat scenarios are handled manually today

**Script**: `copycalibration.py`

#### `2f. DELETE RAW and WBPP calibration.bat`
**Purpose**: Cleanup of processed raw data and calibration directories

**Process**:
1. **RAW Directory Cleanup**:
   - Deletes FITS files within calibration subtrees (bias, darks, flats) in raw directory
   - Deletes empty directories in raw subdirectory tree after file deletion

2. **WBPP Calibration Directory**:
   - Deletes all contents in `D:\WBPP\_calibration` directory (simple wipe)

**Enhancement Needed**:
- **Safety Check**: Before deletion, verify that corresponding entries exist in the calibration libraries (`_Bias Library`, `_Dark Library`, `_Flat Stash`) for the raw calibration files being deleted. This ensures no data loss.

**Future Automation Opportunity**:
- **Integrated Calibration Workflow**: This deletion step could be part of a fully automated process: create master calibration frames (via PixInsight CLI after blinking), copy to libraries, verify library entries, then automatically clean up raw files. This would create a seamless pipeline from raw calibration frames to library-ready masters.

**Script**: `prepare-delete-calibration.py`

#### `2f. MANUAL move BLINK to DATA (no missing darks or flats).txt`
**Purpose**: Reminder for manual move operation from Blink directory to Data directory

**Current State**: Manual process

**Enhancement Needed**:
- **Automation**: Automatically move files from Blink to Data directory
- **Conditional Logic**: Only move if and only if darks and flats for that dataset exist
- **Failure Handling**: If calibration frames missing, keep files in Blink directory
- **Benefit**: Existence in Blink directory would indicate missing calibration frames requiring attention

**Ties to**: Calibration frame copying (`2d`)

#### `2g. PREPARE & REPORT +Data+ update, accepted, csv and totals.bat`
**Purpose**: Database updates and reporting after data processing

**Process**:
1. **Database Updates**:
   - Reads all files in Data directories
   - Updates astrophotography database with accepted counts
   - Updates scheduler database with accepted counts

2. **File Generation**:
   - Creates/updates CSV files representing collected data
   - Creates/updates JSON files with totals
   - JSON totals help determine if more data capture is needed or if manual review is required

3. **Reporting**:
   - Generates reports showing datasets that meet or exceed target/desired data collection goals

**Status**: Works well, no changes needed

**Scripts**:
- `database-update.py` - Updates databases from Data folders
- `scheduledb-update-accepted.py` - Updates accepted counts in scheduler DB
- `summary.py` - Generates CSV and JSON summaries
- `report.py` - Final reporting

#### `2h. UPDATE sky maps.bat`
**Purpose**: Generates visual sky maps showing imaging coverage

**Process**:
- Generates sky maps for different focal length ranges:
  - Short: 0-300mm (`skymap-short.png`)
  - Medium: 300-1000mm (`skymap-medium.png`)
  - Long: 1000-10000mm (`skymap-long.png`)
  - All: 0-10000mm (`skymap-all.png`)
- Visual representation of what has been imaged over the years

**Status**: Works beautifully, no changes needed

**Script**: `astrophotography-visualization.py`

#### `2i. BACKUP to X.bat`
**Purpose**: Backup to external drive

**Process**:
- Uses Robocopy to mirror directories to external drive X:
  - `F:\Astrophotography` → `X:\Astrophotography` (mirror with 32 threads)
  - `F:\Photography` → `X:\Photography` (mirror with 32 threads)
- `/MIR` flag creates a mirror (deletes files on destination that don't exist on source)
- `/MT:32` enables multithreaded copying with 32 threads for faster performance

**Status**: Works fine, just run it

---

## Stage 3: Rarely Used / Legacy Scripts

**Purpose**: Information and reporting scripts that are rarely executed (some not used for years)

### Files

#### `3a. REPORT.bat`
- **Purpose**: Information reporting - what's in data directories, what needs masters, what's processing, what's baking
- **Status**: Useful, may be worth keeping
- **Script**: `report.py`

---

## Stage 4: Scheduler Database Management

**Purpose**: Managing targets, desired exposure counts, and priorities in the NINA Scheduler Plugin database

### Files

#### `4a. SCHEDULER update targets.bat`
**Purpose**: Discovers and adds new targets defined in NINA

**Process**:
- Reads target definitions from NINA XML files (one per target)
- Queries scheduler database to determine what needs to be added
- Adds new targets to database

**Status**: Works, but has some nuance that would be nice to clean up

**Script**: `scheduledb-update-targets.py`

#### `4b. SCHEDULER update desired - export + import.bat`
**Purpose**: Full workflow for managing desired exposure counts and priorities

**Process**:
1. **Export**: Creates CSV files representing all desired data for particular rigs
2. **Manual Edit**: Opens CSVs in LibreOffice for editing:
   - Modify desired count for each filter per target
   - Adjust priorities
3. **Import**: Updates desired counts in scheduler database from edited CSVs

**Note**: Rigs are static for multiple years at a time, so setup is infrequent

**Scripts**:
- `scheduledb-export-csv.py` - Exports desired data to CSV
- `scheduledb-import-csv.py` - Imports CSV updates to database

#### `4c. SCHEDULER update desired - import.bat`
**Purpose**: Import-only workflow for CSV updates

**Usage Scenarios**:
- Tweaking desired dataset without full export
- Re-running import after fixing bugs
- Streamlining process when export would clobber existing CSV changes

**Script**: `scheduledb-import-csv.py`

#### `4d. SCHEDULER disable unused projects.bat`
**Purpose**: Disables unused projects cluttering the view

**Status**: Written to clean up view, wasn't perfect, hasn't been run in a long time

**Script**: `scheduledb-disable-unused-projects.py`

#### `4e. SCHEDULER update accepted.bat`
**Purpose**: Updates accepted counts in scheduler database

**Status**: Unknown functionality - hasn't been run, user doesn't remember what it does

---

## Stage 5: Backup Operations

### Files

#### `5. SCHEDULER backup to Dropbox.bat`
**Purpose**: Backup scheduler database to Dropbox for syncing with other projects

**Process**:
- Copies `schedulerdb.sqlite` from NINA directory (`%LocalAppData%/NINA/SchedulerPlugin/`) to specific Dropbox location
- Enables sync with other projects

**Usage**: Run only if scheduler database is modified directly through NINA (e.g., modifying rig metadata, profiles, or filters that are not managed by this process)

**Script**: `scheduledb-backup.py`

---

## Supporting Files

### Configuration Files
- `database-config.json`: Profile configurations extracted from NINA
- `*.profile`: NINA profile files

### Data Files
- `astrophotography.sqlite`: Custom astrophotography database (copy)
- `desired-*.csv`: CSV files for desired exposure counts per profile

### Output Files
- `skymap-*.png`: Generated sky maps for different focal length ranges

### Utilities
- `sqlite3.exe`: SQLite command-line tool for database access (installed in user PATH at `%USERPROFILE%\bin`)

---

## Key Refactoring Opportunities

### High Priority

1. **Key-Value Pair Preservation** (`2a`):
   - Preserve non-excluded key-value pairs from file paths during move operation
   - Insert key-value pairs into FITS headers for consistency (see `2b` below)
   - This is the right approach but requires careful testing due to file modification risk
   - Should be implemented as a distinct, reusable script that can process any root directory
   - Enables retroactive cleanup of older datasets that have path-encoded metadata

2. **FITS Header Insertion** (`2b` - To be created):
   - Insert non-standard key-value pairs from file paths into FITS files
   - Required prerequisite before master flat/dark/bias creation process (`2d`)
   - Must be a distinct, reusable script for retroactive processing
   - Requires extensive testing due to file modification risk

3. **Calibration Frame Copy Refactoring** (`2d`):
   - Break up four distinct operations into separate, clear functions
   - Implement missing flat handling (previous night, skip with report, future night)

4. **Automated Blink-to-Data Move** (`2f`):
   - Automate move from Blink to Data directory
   - Conditional: only move if darks and flats exist for dataset
   - Keep in Blink if calibration frames missing (indicates action needed)

### Medium Priority

5. **Median Value Analysis** (`2a` - Future):
   - Implement median value comparison within datasets
   - Detect cloud-induced deviations beyond star quality metrics

6. **Scheduler Script Cleanup** (`4a`, `4d`, `4e`):
   - Clean up nuances in update targets script
   - Review and potentially fix/remove disable unused projects
   - Document or remove update accepted script

### Low Priority / Cleanup

7. **Legacy Script Removal** (Stage 3):
   - Remove `3b`, `3c`, `3d` (user will handle)
   - Keep `3a` if useful

---

## Common Scripts Reference

The `scripts/` subdirectory contains Python scripts that implement the core logic:

- **`common.py`**: Shared FITS header reading and file path logic
- **`database.py`**: Database access and operations
- **`database-create.py`**: Database schema creation
- **`database-update.py`**: Updates databases from file system
- **`prepare-raw.py`**: File movement and organization
- **`cull.py`**: Quality control filtering
- **`copycalibration.py`**: Calibration frame management
- **`summary.py`**: CSV and JSON summary generation
- **`report.py`**: Reporting functionality
- **`astrophotography-visualization.py`**: Sky map generation
- **Scheduler scripts**: Various scripts for scheduler database management

---

## Workflow Summary

### Typical Nightly Workflow (Stage 2)
1. Capture images with NINA → Raw directory
2. Run `2a` → Move and cull images
3. Run `2b` → Insert key-value pairs into FITS headers (when implemented)
4. Run `2c` → Manually blink flats and lights
5. Run `2d` → Copy calibration frames
6. Run `2f` → Delete processed raw data
7. Run `2f` (manual) → Move from Blink to Data (if calibration frames exist)
8. Run `2g` → Update databases and generate reports
9. Run `2h` → Update sky maps (optional, fun)
10. Run `2i` → Backup to external drive

### Periodic Workflow (Stage 4)
- Run `4a` → Update targets when adding new imaging targets
- Run `4b` or `4c` → Update desired exposure counts and priorities

### Setup Workflow (Stage 1)
- Run `1a` and `1b` → When creating new profile or significantly changing rig

---

## Notes for Refactoring

- **Database Constraints**: SchedulerDB modifications must be backwards-compatible and additive only
- **Idempotency**: Setup scripts should remain idempotent (UPSERT behavior)
- **File Safety**: FITS header modifications require careful risk assessment
- **Manual Steps**: Some manual steps (blinking) are intentional quality control checkpoints
- **Rig-Specific Logic**: Some scripts contain rig-specific configurations that may need abstraction
