#!/usr/bin/perl
#
# PROGRAM: earthaccess_driver.pl is the operational driver for the EARTHACCESS-2
# processing.
# 
# 25Aug10 R. Lucchesi - initial implementation.
# 17Nov26 W. Davis    - adapted for earthaccess python module implementation
# The setting of the options and the module lookup paths will
# be done first using the BEGIN subroutine.  This section of the
# program executes before the rest of the program is even compiled.
# This way, a new path set via the -P option can be used to locate
# the modules to include at compile time while the remainder of the
# program is compiled.

BEGIN {

# Keep track of errors within BEGIN block.

   $die_away = 0;
# Initialize output listing location

   $opt_O = 0;

# This module contains the getopts() subroutine.

   use Getopt::Std;
   use Getopt::Long;

# Get options and arguments
   
   $num_args=$#ARGV;
   warn "DEBUG before GetOptions: ARGV = [@ARGV]\n";
   my $ok = GetOptions  ('E=s',\$opt_E,
		'P=s',\$opt_P,
		'R=s',\$opt_R,
		'O=s',\$opt_O,
		'd=s',\$opt_d,
                'a',\$opt_a,
                'b',\$opt_b,
                'f',\$opt_f,
		't=s',\$opt_t,
        	'sched_cnfg:s',\$sched_cnfg,
            	'sched_id=s',\$sched_id,
            	'sched_synp:s',\$sched_synp,
            	'sched_c_dt:s',\$sched_c_dt,
            	'sched_dir:s',\$sched_dir,
            	'sched_sts_fl:s',\$sched_sts_fl,
            	'sched_hs:s',\$sched_hs );

warn "DEBUG after GetOptions (ok=$ok): leftover ARGV = [@ARGV]\n";

# Processing environment

   $env = "ops";

# The pre-processing configuration file.

   if ( defined( $opt_E ) ) {
      $PREP_CONFIG_FILE = $opt_E;
   } else {
      $PREP_CONFIG_FILE = "DEFAULT";
   }

# Path to directory containing other GEOS DAS programs.
# Directory $GEOSDAS_PATH/bin will be searched for these
# programs.

   if ( defined( $opt_P ) ) { 
      $GEOSDAS_PATH = $opt_P;
   } else {
      $GEOSDAS_PATH = "DEFAULT";
   }

# Location of run-time configuration file.

   if ( defined( $opt_R ) ) { 
      $RUN_CONFIG_FILE = $opt_R;
   } else {
      $RUN_CONFIG_FILE = "DEFAULT";
   }


#  If earthaccess_driver.pl is initiated by the scheduler, construct table
# info. for "task_state" table of scheduler

   if ( defined( $sched_id ) )
   {
      $tab_status = 1;
      $tab_argv = "$sched_cnfg, $sched_id, $sched_synp, $sched_c_dt";
      $fl_name = "$sched_id";
   }

# ID for the preprocessing run.

$prep_ID = "flk";

# Location for output listings

   if ( $opt_O ) { 
      system ("mkdir -p $opt_O");
      if ( -w "$opt_O" ) {
        $listing_file    = "$opt_O/${sched_id}_${prep_ID}.$$.listing";
        $listing_file_gz    = "$opt_O/${sched_id}_${prep_ID}.$$.listing_gz";
        print "Standard output redirecting to $listing_file\n";
        open (STDOUT, ">$listing_file");
        open (STDERR, ">&" . STDOUT);
      }
      else {
        print "$0: WARNING: $opt_O is not writable for listing.\n";
      }
   }else{
        $listing_file = "STDOUT";
   }

   if ( ${num_args} < 0 || $#ARGV != -1 ) {
       print STDERR <<'ENDOFHELP';
Usage:

   earthaccess_driver.pl [-E Prep_Config] [-P GEOSDAS_Path] [-R Run_Config] [ -O output_location ] [ -d process_date ] [ -t synoptic_time ]

   Normal options and arguments:

   -O output_location
         If this option is specified, output listings (both STDERR and STDOUT) will be
         placed in the directory "output_location."  

   -E Prep_Config
         The full path to the preprocessing configuration file.  This file contains
         parameters needed by the preprocessing control programs. If not given, a
         file named $HOME/$prep_ID/Prep_Config is used.  earthaccess_driver.pl exits with an
         error if neither of these files exist.

         The parameters set from this file are

         EARTHACCESS_BASE           
            This is the base installation directory of the EARTHACCESS-3 download script.

         EARTHACCESS_STAGE
            Alternate staging location for this data.  If this parameter is present in the
            Prep_Config file, the EARTHACCESS data will be copied here.
	 
         EARTHACCESS_PYTHON_PATH
            Path to python
	
	EARTHACCESS_BASE = /home/dao_ops/operations/GIT-OPS/EARTHACCESS_DOWNLOADS
	EARTHACCESS_TYPES = VJ110C1
	EARTHACCESS_STAGE  = /discover/nobackup/projects/gmao/input/gmao_ops/obs/reanalysis/land/VIIRS/NOAA20
	EARTHACCESS_PYTHON_PATH = /home/dao_ops/operations/GIT-OPS/EARTHACCESS_DOWNLOADS/EARTHACCESS/bin/python

   -d process_date
         Date in YYYYMMDD format to process.  If not given, then today's date (in
         terms of GMT) will be processed.

   -P GEOSDAS_Path
         Path to directory containing other GEOS DAS programs.  The path is 
         $GEOSDAS_PATH, where $GEOSDAS_PATH/bin is the directory containing these
         programs.  If -P GEOSDAS_Path is given, then other required programs not 
         found in the directory where this program resides will be obtained from 
         subdirectories in GEOSDAS_Path - the subdirectory structure is assumed 
         to be the same as the operational subdirectory structure.  The default is 
         to use the path to the subdirectory containing this program, which is what 
         should be used in the operational environment.

   -R Run_Config
         Name of file (with path name, if necessary) to read to obtain the 
         run-time (execution) configuration parameters.  earthaccess_driver.pl reads this
         file to obtain configuration information at run time.  

         If given, earthaccess_driver.pl uses this file.  Otherwise, earthaccess_driver.pl looks for a 
         file named "Run_Config" in the user's home directory, then the 
         $GEOSDAS_PATH/bin directory.  $GEOSDAS_PATH is given by the -P option if
         set, or it is taken to be the parent directory of the directory in which this
         script resides.  It is an error if earthaccess_driver.pl does not find this file, 
         but in the GEOS DAS production environment, a default Run_Config file is always 
         present in the bin directory.

ENDOFHELP
      $die_away = 1;
   }

# This module locates the full path name to the location of this file.  Variable
# $FindBin::Bin will contain that value.

   use FindBin;

# This module contains the dirname() subroutine.

   use File::Basename;

# This module finds the current working directory
   use Cwd;

# If default GEOS DAS path, set path to parent directory of directory where this
# script resides.  

   if ( $GEOSDAS_PATH eq "DEFAULT" ) {
      $GEOSDAS_PATH = dirname( $FindBin::Bin );
   }
# Set name of the bin directory to search for other programs needed by this one.

   $BIN_DIR = "$GEOSDAS_PATH/bin";

# Get the name of the directory where this script resides.  If it is different 
# than BIN_DIR, then this directory will also be included in the list of 
# directories to search for modules and programs.

   $PROGRAM_PATH = $FindBin::Bin;

# Now allow use of any modules in the bin directory, and (if not the same) the
# directory where this program resides.  (The search order is set so that
# the program's directory is searched first, then the bin directory.)

   if ( $PROGRAM_PATH ne $BIN_DIR ) {
      @SEARCH_PATH = ( $PROGRAM_PATH, $BIN_DIR );
   } else {
      @SEARCH_PATH = ( $BIN_DIR );
   }

}	# End BEGIN

# Any reason to exit found during the BEGIN block?

if ( $die_away == 1 ) {
   exit 1;
}

# Include the directories to be searched for required modules.

use lib ( @SEARCH_PATH );

# Set the path to be searched for required programs.

$ENV{'PATH'} = join( ':', @SEARCH_PATH, $ENV{'PATH'} );

# This module contains the extract_config() subroutine.
use Extract_config;

# Archive utilities: gen_archive
use Arch_utils;

# This module contains the z_time(), dec_time() and date8() subroutines.
use Manipulate_time;

# Error logging utilities.
use Err_Log;

# Record FAILED to schedule status file.
use Recd_State;

# This module contains the mkpath() subroutine.

use File::Path;
use File::Copy;

# This module contains the rget() routine.

use Remote_utils;

# This module contains the julian_day subroutine.

use Time::JulianDay;

#Initialize exit status

$exit_stat = 0;

# Write start message to Event Log

err_log (0, "$sched_id", "$prep_ID","$env","-1",
        {'err_desc' => "$prep_ID $sched_id job has started - Standard output redirecting to $listing_file"});

# Use Prep_Config file under the preprocessing run's directory in the user's home directory
# as the default.

if ( "$PREP_CONFIG_FILE" eq "DEFAULT" ) {
   $PREP_CONFIG_FILE = "$ENV{'HOME'}/$prep_ID/Prep_Config";
}

# Set the date if it was not given.
# If date was not given, adjust time back if we are running 18z after the 00z boundary.

if ( defined( $opt_d ) ) {
	$process_date = $opt_d; 
} 

else {
	( $process_date, $current_time ) = z_time();
}

$err_time = "${process_date}";

$start_window="T00:00:00Z";
$end_window="T23:59:59Z";
# Determination of start and end time from synoptic time input
if ( defined( $opt_t ) ) {
	if ( $opt_t eq '00' ) {
                print "Time Window Centered on ${opt_t}Z.\n";
                $start_window = "T21:00:00Z";
                $end_window = "T02:59:59Z";
                print "$start_window - $end_window\n";
        }
        elsif ($opt_t eq '06') {
                print "Time Window Centered on ${opt_t}Z.\n";
                $start_window = "T03:00:00Z";
                $end_window = "T08:59:59Z";
        }
        elsif ($opt_t eq '12') {
                print "Time Window Centered on ${opt_t}Z.\n";
                $start_window = "T09:00:00Z";
                $end_window = "T14:59:59Z";
        }
        elsif ($opt_t eq '18') {
                print "Time Window Centered on ${opt_t}Z.\n";
                $start_window = "T15:00:00Z";
                $end_window = "T20:59:59Z";
        }
} 
else {
        print "No Time Window defined. Pull for entire day $opt_d.\n";

}

# Does the Prep_Config file exist?  If not, die.
if ( ! -e "$PREP_CONFIG_FILE" ) {
    err_log (4, "$sched_id", "$err_time","$prep_ID","-1",
	     {'err_desc' => "error $PREP_CONFIG_FILE not found."});
    die "error $PREP_CONFIG_FILE not found.";
}

# Read from Prep_Config environment settings needed by EARTHACCESS processing.
( $EARTHACCESS_TYPES = extract_config( "EARTHACCESS_TYPES", $PREP_CONFIG_FILE, "NONE" ) ) ne "NONE"
   or die "($sched_id) ERROR - can not set EARTHACCESS_TYPES configuration value\n";

( $EARTHACCESS_BASE = extract_config( "EARTHACCESS_BASE", $PREP_CONFIG_FILE, "NONE" ) ) ne "NONE"
   or die "($sched_id) ERROR - can not set EARTHACCESS_BASE configuration value\n";

( $EARTHACCESS_PYTHON_PATH = extract_config( "EARTHACCESS_PYTHON_PATH", $PREP_CONFIG_FILE, "NONE" ) ) ne "NONE"
   or die "($sched_id) WARNING - can not set EARTHACCESS_PYTHON_PATH configuration value\n";


# Read directory information for input data.

( $EARTHACCESS_STAGE = extract_config( "EARTHACCESS_STAGE", $PREP_CONFIG_FILE, "NONE" ) ) ne "NONE"
   or print "($sched_id) WARNING - can not set EARTHACCESS_STAGE configuration value\n";

( $MIN_FILES = extract_config( "MIN_FILES", $PREP_CONFIG_FILE, "NONE" ) ) ne "NONE"
   or print "($sched_id) NOTIFICATION - MIN_FILES configuration value left unset in PrepConfig\n";


# Get output directories

#### Prep Config Example Input
#EARTHACCESS_BASE = /home/dao_ops/operations/GIT-OPS/EARTHACCESS_DOWNLOADS
#EARTHACCESS_TYPES = VJ110C1
#EARTHACCESS_STAGE  = /discover/nobackup/projects/gmao/input/gmao_ops/obs/reanalysis/land/VIIRS/NOAA20
#EARTHACCESS_PYTHON_PATH = /home/dao_ops/operations/GIT-OPS/EARTHACCESS_DOWNLOADS/EARTHACCESS/bin/python
#
#Usage:
#  /path/to/python $EARTHACCESS_BASE/download_w_earthaccess.py instrument.yaml start[yyyy-mm-dd] end[yyyy-mm-dd]
#
#instrument.yaml
#search_parameters:
#  dataset_name: "vj110c1"
#  
#download_settings:
#  output_dir: "/discover/nobackup/projects/gmao/input/gmao_ops/obs/reanalysis/land/VIIRS/VJ110C1"

# Set environment paths. For now, this is hard-wired.

 if ( "${EARTHACCESS_PYTHON_PATH}" eq "NONE" ) {
     $ENV{'PYTHONPATH'} = "${EARTHACCESS_BASE}/EARTHACCESS/bin/python";
 }
 else {
     $ENV{'PYTHONPATH'} = "${EARTHACCESS_PYTHON_PATH}";
 }

$ENV{'PATH'} = join( ':', "${EARTHACCESS_BASE}:$ENV{'PYTHONPATH'}:/discover/nobackup/projects/gmao/share/dasilva/bin/", $ENV{'PATH'} );

do "/usr/share/modules/init/perl";
# module ("purge");

#foreach $var (sort(keys(%ENV))) {
#    $val = $ENV{$var};
#    $val =~ s|\n|\\n|g;
#    $val =~ s|"|\\"|g;
#    print "${var}=\"${val}\"\n";
#}


#**********************#
# Start the processing #
#**********************#

print "Starting EARTHACCESS download script.\n";
print "Download $EARTHACCESS_TYPES for $process_date\n";

module ("list");
print "PYTHONPATH=$ENV{'PYTHONPATH'}\n";
print "PATH=$ENV{'PATH'}\n";
$start_tokens    = "%y4-%m2-%d2";
$end_tokens      = "%y4-%m2-%d2";
if ( $opt_t eq '00' ) {
	($beg_date, $beg_time) = tick ("$process_date", "${opt_t}0000", -86400);
	$start_resolved  = token_resolve("${start_tokens}", $beg_date);
	$start_date      = "${start_resolved}${start_window}";

        $end_resolved    = token_resolve("${end_tokens}", $process_date);
        $end_date        = "${end_resolved}${end_window}";

	print "start = $start_date\n end = $end_date\n";

}
else {
        $start_resolved  = token_resolve("${start_tokens}", $process_date);
        $start_date      = "${start_resolved}${start_window}";
	
        $end_resolved    = token_resolve("${end_tokens}", $process_date);
        $end_date        = "${end_resolved}${end_window}";

        print "start = $start_date\n end = $end_date\n";

}

my ($year, $month, $day) = $process_date =~ /(\d{4})(\d{2})(\d{2})/;
print "$year : $month : $day\n";
system ("mkdir -p $EARTHACCESS_STAGE"); 
print "FILE STAGE DIR = ${EARTHACCESS_STAGE}\n";

chdir("${EARTHACCESS_BASE}") or die "Cannot change to directory '$directory': $!\n";
# we change dir to the script install location and then activate it's python environment
system("source EARTHACCESS/bin/activate.csh");
system("which python");
my $current_dir = getcwd();
print "Current directory is $current_dir\n";
print "opt_f = $opt_f\n";
# -f flag tells the python module to download the file whether I have it or not. this catches updates.
# -F is a force flag that comes from DBOSS that tells us whether or not to sent COMPLETE message when we don't have a file.
if ( $opt_f ) { $cmd = "$ENV{'PYTHONPATH'} download_w_earthaccess.py -c ${EARTHACCESS_TYPES}.yaml -s $start_date -e $end_date -f force -v "; }
else          { $cmd = "$ENV{'PYTHONPATH'} download_w_earthaccess.py -c ${EARTHACCESS_TYPES}.yaml -s $start_date -e $end_date -v"; }


print "$cmd\n";
$rc=system("$cmd");
print "RETURN CODE=$rc\n";

if ($rc != 0 && ! $opt_f ) {
	err_log (4, "$sched_id", "$err_time","$prep_ID","-1",
		{'err_desc' => "Error running shell downloading script.  Check listing."});
	recd_state( $sched_id, FAILED, $tab_argv, $sched_dir, $sched_sts_fl );
	die "error running shell downloading script.\n";
}
elsif ($rc != 0 && $opt_f) {
	err_log (4, "$sched_id", "$err_time","$prep_ID","-1",
        	{'err_desc' => "Error running shell downloading script. Job is being forced."});
}
#### insert trimming logic here
# read from the yaml file whether lvl1 (trim) or lvl 2 (do not trim)
# if lvl 1
#   mkdir -p type.trimmed/yyyy/jjj
#   trim all files present in work dir NOT present in stage dir and place in stage dir
# if lvl 2
#   copy all lvl 2 files to stage dir
# double check when the work dir gets cleaned. should be cleaned by cleanfs via cron

#### end of trimming logic
#### insert file check logic here
if ( ${MIN_FILES} eq "NONE" ) {
	print "No MIN_FILES parameter set, continuing on...\n";
}
else {
	my $directory_template = "${EARTHACCESS_STAGE}/Y%y4/M%m2/D%d2";
	my $target_directory   = token_resolve("${directory_template}", $process_date);
	my $latest_file_count = 0;

	if ( opendir(my $dh, $target_directory) ) {
        	my @latest_files = grep { -f "$target_directory/$_" } readdir($dh);
        	closedir($dh);
        	$latest_file_count = scalar @latest_files;
        	print "Directory file count is $latest_file_count.\n";
	}    
	else {
		err_log (4, "$sched_id", "$err_time","$prep_ID","-1",
			{'err_desc' => "Can not open directory $target_directory. Check listing.\n"});
		recd_state( $sched_id, FAILED, $tab_argv, $sched_dir, $sched_sts_fl );
		die "Can not open directory $target_directory. Check listing.\n";
	}

	if ( $latest_file_count >= $MIN_FILES ) {
		print "MIN_FILES threshold of $MIN_FILES met, continuing...\n";
	}
	else {
		err_log (4, "$sched_id", "$err_time","$prep_ID","-1",
			{'err_desc' => "MIN_FILE threshold of $MIN_FILES not met.  Check listing."});
		recd_state( $sched_id, FAILED, $tab_argv, $sched_dir, $sched_sts_fl );
		die "MIN_FILE threshold of $MIN_FILES not met.  Check listing.\n";
	}
}
#### end of file check logic
########################
# Rename output listings
########################

if ( $opt_O ) {
    system ("mv $listing_file $opt_O/EARTHACCESS_${prep_ID}.${err_time}.listing");
}

#  If earthaccess_driver.pl is initiated by the scheduler and the output file size
# is not zero, write COMPLETE to a task status file.

if ( defined( $sched_id ) && $tab_status != 0 ){
     recd_state( $sched_id, "COMPLETE", $tab_argv, $sched_dir, $sched_sts_fl );
}

print "\nFinished.  ";

exit 0;
