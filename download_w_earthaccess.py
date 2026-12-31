#!/gpfsm/dhome/dao_ops/operations/GIT-OPS/EARTHACCESS_DOWNLOADS/EARTHACCESS/bin/python

import earthaccess
import sys
import os
import yaml
import argparse
from datetime import datetime
import logging

def setup_logging(verbose):
    """
    Sets up the logging configuration. 
    If verbose is True, it logs DEBUG level messages. Otherwise, just INFO and above.
    Logs are sent to both the console and a log file.
    """
    log_level = logging.DEBUG if verbose else logging.INFO
    
    # Configure{resolved output dir} the logging module
    logging.basicConfig(
        level=log_level,
        format='%(asctime)s [%(levelname)s] %(message)s',
        datefmt='%Y-%m-%d %H:%M:%S',
        handlers=[
            logging.StreamHandler(sys.stdout),          # Output to console
            logging.FileHandler("download_script.log")  # Output to a file
        ]
    )

def load_config(config_path):
    """Reads the YAML configuration file."""
    logging.debug(f"Attempting to load configuration file: {config_path}")
    try:
        with open(config_path, 'r') as file:
            config = yaml.safe_load(file)
            logging.info(f"Successfully loaded configuration from {config_path}")
            return config
    except FileNotFoundError:
        logging.error(f"Configuration file '{config_path}' not found.")
        sys.exit(1)
    except yaml.YAMLError as err:
        logging.error(f"Error parsing YAML file: {err}")
        sys.exit(1)

def main():
    parser = argparse.ArgumentParser(description="Search and download data based on time and name.")
    
    # Define the command line arguments
    parser.add_argument('-c', '--config', type=str, default='config.yaml', 
                        help="Path to the YAML configuration file.")
    parser.add_argument('-s', '--start_date', type=str, 
                        help="Start date")
    parser.add_argument('-e', '--end_date', type=str, 
                        help="End date")

    parser.add_argument('-f', '--force_complete', type=str,
                        help="End date")

    parser.add_argument('-v', '--verbose', action='store_true',
                        help="Enable verbose DEBUG logging.")    

    # Parse the arguments
    args       = parser.parse_args()

    setup_logging(args.verbose)

    # Assuming date strings are in format "YYYY-MM-DD"
    try:
        # Grab just the first 10 characters (YYYY-MM-DD) for parsing
        dt_start = datetime.strptime(args.start_date[:10], "%Y-%m-%d")
        logging.debug(f"Start Date identified as  {dt_start}")

    except ValueError:
        logging.error(f"Error parsing start date: {args.start_date}. Expected YYYY-MM-DD.")
        sys.exit(1)


    # Load parameters from YAML
    config     = load_config(args.config)
    start_date = args.start_date
    end_date   = args.end_date
    
    # Extract variables
    search_params = config.get('search_parameters', {})
    dl_settings   = config.get('download_settings', {})
    file_format   = config.get('filename_format', {})

    name          = search_params.get('dataset_name')
    output_dir    = dl_settings.get('output_dir')
    strip_timestamp  = file_format.get('strip_timestamp')
    try:
        subdir_format = dl_settings.get('subdir_format') 
    except:
        subdir_format = "Y%Y/M%m/D%d"
    # Resolve Output Directory
    date_subdirs = dt_start.strftime(subdir_format)
    resolved_output_dir = os.path.join(output_dir, date_subdirs)
    os.makedirs(resolved_output_dir, exist_ok=True)
    os.chmod(resolved_output_dir,0o755)
    
    # Validate required parameters exist
    if not all([name, output_dir]):
        logging.error(f"Error: Missing required search parameters (dataset_name:{name} or output_dir:{output_dir} in YAML.")
        sys.exit(1)

    # Execute
    # 1. Login
    earthaccess.login()

    # 2. Search
    results = earthaccess.search_data(
        short_name=name,
        temporal=(start_date, end_date)
	)

    # 3. Access
    if (args.force_complete):
        try:
            files = earthaccess.download(results, resolved_output_dir)
        except:
            logging.error(f"Error: Could not download data for {name} between {start_date} and {end_date}. Forcing success anyway.")
            sys.exit(0)
    else:

        try:
            files = earthaccess.download(results, resolved_output_dir)
            [print(f) for f in files]
        except:
            logging.error(f"Error: Could not download data for {name} between {start_date} and {end_date}. This job FAILED.")
            print(f"Error: Could not download data for {name} between {start_date} and {end_date}. This job FAILED.")
            sys.exit(1)

    try:
        print ("adjust perms for all files in resolved output dir")
        [os.chmod(f,0o644) for f in files]
    except:
        logging.error(f"Error: Could not set permissions for data at {resolved_output_dir} between {start_date} and {end_date}. This job FAILED.")
        print(f"Error: Could not set permissions for data at {resolved_output_dir} between {start_date} and {end_date}. This job FAILED.")
        sys.exit(1)

    if (strip_timestamp):
        for f in files:
          name_array = os.path.basename(f).split('.')
          new_name   = ".".join([name_array[0], name_array[1], name_array[2], name_array[4]])
          new_f   = os.path.join(resolved_output_dir, new_name)
          os.rename(f, new_f)

if __name__ == "__main__":
    main()
