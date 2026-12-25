# Copyright 2023 ETH Zurich and University of Bologna.
# Solderpad Hardware License, Version 0.51, see LICENSE for details.
# SPDX-License-Identifier: SHL-0.51

# Authors:
# - Tobias Senti      <tsenti@ethz.ch>
# - Jannis Schönleber <janniss@iis.ee.ethz.ch>
# - Philippe Sauter   <phsauter@iis.ee.ethz.ch>

# Stage 01: Initialization, Floorplan, and Power Grid
#
# This stage performs:
# - Reading and linking the netlist
# - Reading timing constraints
# - Connecting global power nets
# - Creating the floorplan (die/core area, macro placement, IO placement)
# - Generating the power distribution network
#
# Required environment variables:
#   PROJ_NAME    - Project name (e.g., "croc")
#   NETLIST      - Path to synthesized netlist
#   TOP_DESIGN   - Top module name
#
# Output checkpoint: 01_${PROJ_NAME}.floorplan

###############################################################################
# Setup
###############################################################################
source scripts/startup.tcl

utl::report "###############################################################################"
utl::report "# Stage 01: FLOORPLAN"
utl::report "###############################################################################"

utl::report "###############################################################################"
utl::report "# 01-01: Initialization"
utl::report "###############################################################################"

# Read and check design
utl::report "Read netlist: ${netlist}"
read_verilog $netlist
link_design $top_design

utl::report "Read constraints"
read_sdc src/constraints.sdc

utl::report "Check constraints"
check_setup -verbose                                      > ${report_dir}/01-01_${proj_name}_checks.rpt
report_checks -unconstrained -format end -no_line_splits >> ${report_dir}/01-01_${proj_name}_checks.rpt
report_checks -format end -no_line_splits                >> ${report_dir}/01-01_${proj_name}_checks.rpt
report_checks -format end -no_line_splits                >> ${report_dir}/01-01_${proj_name}_checks.rpt
utl::report "Connect global nets (power)"
source scripts/power_connect.tcl


utl::report "###############################################################################"
utl::report "# 01-02: Core and Die Area"
utl::report "###############################################################################"
# Dimensions:                          [um]
#   final chip size (4.95sqmm) 2224.0 x 2224.0
#   seal ring thickness       42.0 ,   42.0 x2
#   bonding pad               70.0 ,   70.0 x2
#   io cell depth            180.0 ,  180.0 x2
#   power ring                10.92,   10.92x2
#   ---------------------------------------
#   -> OR die area          2140.0 x 2140.0
#   -> OR core area         1618.2 x 1618.2
# The sealring is added after OpenROAD
# hence the OR die area is the final chip size minus the sealring thickness on each side
# 2140 gives an integer pad pitch (104 um), so the pads of opposite edges stay aligned to the
# TopMetal1 and Metal4 core stripes (power_grid.tcl). It is the largest such die below 5 sqmm;
# at 2020 (96 um) the cells use 70 % of the rows and global routing overflows everywhere.

set chipH    2140; # OR die height (top to bottom)
set chipW    2140; # OR die width (left to right)
set padD      180; # pad depth (edge to core)
set padW       80; # pad width (beachfront)
set padBond    70; # bonding pad size
# power ring: VDD and VSS lines side by side, each wide enough for 3 TopVia1 cuts side by side
# (TV1.d: 3 * 0.42 + 2 * 0.42 + 2 * 0.42 = 2.94 um of TopMetal1)
set powerRingWidth     3.0;  # per line
set powerRingSpacing   1.64; # between the two lines, TM1.b
set powerRingClearance 1.64; # to core and to pads, TM1.b (Metal4 needs at most 0.6, Mn.f)
set powerRing [expr {2 * $powerRingClearance + $powerRingSpacing + 2 * $powerRingWidth}]

# starting from the outside and working towards the core area on each side
set coreMargin [expr {$padD + $padBond + $powerRing}];

utl::report "Initialize Chip"
# coordinates are lower-left x and y, upper-right x and y
initialize_floorplan -die_area "0 0 $chipW $chipH" \
                     -core_area "$coreMargin $coreMargin [expr $chipW-$coreMargin] [expr $chipH-$coreMargin]" \
                     -site "CoreSite"


utl::report "###############################################################################"
utl::report "# 01-03: Padring"
utl::report "###############################################################################"
source src/padring.tcl


##########################################################################
# RAM sizes
##########################################################################
proc macroSize {name} {
  set master [[[ord::get_db_block] findInst $name] getMaster]
  return [list [ord::dbu_to_microns [$master getWidth]] [ord::dbu_to_microns [$master getHeight]]]
}


##########################################################################
# Chip and Core Area
##########################################################################
# core gets snapped to site-grid -> get real values
set coreArea      [ord::get_core_area]
set core_leftX    [lindex $coreArea 0]
set core_bottomY  [lindex $coreArea 1]
set core_rightX   [lindex $coreArea 2]
set core_topY     [lindex $coreArea 3]


##########################################################################
# Tracks 
##########################################################################
# We need to define the metal tracks 
# (where the wires on each metal should go)
make_tracks

# the height of a standard cell, useful to align things
set siteHeight        [ord::dbu_to_microns [[dpl::get_row_site] getHeight]]


utl::report "###############################################################################"
utl::report "# 01-04: Macro Placement"
utl::report "###############################################################################"
# Paths to the instances of macros
utl::report "Macro Names"
source src/instances.tcl

# Placing macros
# use these for macro placement
set floorPaddingX      20.0
set floorPaddingY      20.0
set floor_leftX       [expr $core_leftX + $floorPaddingX]
set floor_bottomY     [expr $core_bottomY + $floorPaddingY]
set floor_rightX      [expr $core_rightX - $floorPaddingX]
set floor_topY        [expr $core_topY - $floorPaddingY]
set floor_midpointX   [expr $floor_leftX + ($floor_rightX - $floor_leftX)/2]
set floor_midpointY   [expr $floor_bottomY + ($floor_topY - $floor_bottomY)/2]
set sramHaloX          1.5
set sramHaloY          1.5

utl::report "Place Macros"

# TopMetal1 core stripe pair k (power_grid.tcl) sits at core_bottomY + tpg1Offset + k * tpg1Pitch;
# the pitch is the pad pitch so the stripes stay clear of the pad straps.
# An SRAM placed 5 um below pair k gets its logic power pins (y 0..38.8) from pair k and its
# array power pins (y 45.5 up to the top) from pair k+1 and above. Mirrored (MX) the windows
# swap, which only works out for the 118.78 um high macros, so the higher instruction cache
# macros sit at the top.
set tpg1Pitch     $westPitch
set tpg1Offset    48.54
set tpg1Straps    [expr {int(floor(($core_topY - $core_bottomY - $tpg1Offset - 20) / $tpg1Pitch)) + 1}]
set sramStripe0Y  [expr {$core_bottomY + $tpg1Offset - 5}]

lassign [macroSize $icache_lo_sram] icacheLoW icacheLoH
lassign [macroSize $icache_hi_sram] icacheHiW icacheHiH
lassign [macroSize $dcache_lo_sram] dcacheW   dcacheH
lassign [macroSize $bitmap_sram]    bitmapW   bitmapH
set icacheH [expr {max($icacheLoH, $icacheHiH)}]

# tapcell removes the rows next to a macro when fewer than 6 rows remain to the core edge
set kTop     [expr {int(floor(($core_topY - 6 * $siteHeight - $icacheH - $sramStripe0Y) / $tpg1Pitch))}]
set kBottom  [expr {int(ceil(($core_bottomY + 6 * $siteHeight - $sramStripe0Y) / $tpg1Pitch))}]
set kMiddle  [expr {($kTop + $kBottom) / 2}]

set sramTopY    [expr {$sramStripe0Y + $kTop * $tpg1Pitch}]
set sramMiddleY [expr {$sramStripe0Y + $kMiddle * $tpg1Pitch}]
set sramBottomY [expr {$sramStripe0Y + $kBottom * $tpg1Pitch}]

# Instruction cache: top, pins facing down
placeInstance $icache_lo_sram $floor_leftX                        $sramTopY    R0
placeInstance $icache_hi_sram [expr {$floor_rightX - $icacheHiW}] $sramTopY    R0
# Revocation bitmap: centered, pins facing down. The placement fills every area that is only open
# to one side and global routing overflows at its opening: at the left or right core edge the
# bitmap leaves such a pocket towards the data cache, in the top right corner a strip above the
# instruction cache.
placeInstance $bitmap_sram    [expr {$floor_midpointX - $bitmapW / 2}] $sramMiddleY R0
# Data cache: bottom, pins facing up
placeInstance $dcache_lo_sram $floor_leftX                        $sramBottomY MX
placeInstance $dcache_hi_sram [expr {$floor_rightX - $dcacheW}]   $sramBottomY MX
# Below the data cache hi macro the rows are only open to the sides, the logic placed there
# overflows global routing at both ends
set dcacheBlockage [list [ord::microns_to_dbu [expr {$floor_rightX - $dcacheW}]] \
                         [ord::microns_to_dbu $core_bottomY] \
                         [ord::microns_to_dbu $core_rightX] [ord::microns_to_dbu $sramBottomY]]
odb::dbBlockage_create [ord::get_db_block] {*}$dcacheBlockage

utl::report "SRAM rows y: top $sramTopY middle $sramMiddleY bottom $sramBottomY (stripe pairs $kTop $kMiddle $kBottom of $tpg1Straps)"
utl::report "SRAM horizontal gaps: top [expr {$floor_rightX - $icacheHiW - $floor_leftX - $icacheLoW}] bottom [expr {$floor_rightX - $floor_leftX - 2 * $dcacheW}]"
utl::report "SRAM vertical gaps to core boundary: top [expr {$core_topY - $sramTopY - $icacheH}] bottom [expr {$sramBottomY - $core_bottomY}]"
utl::report "SRAM row-cut halo: x $sramHaloX y $sramHaloY"

# defined in init_tech.tcl
insertTapCells
# Tap and endcap cells in the blockage below the data cache are not on usable rows
lassign $dcacheBlockage blockX1 blockY1 blockX2 blockY2
foreach inst [[ord::get_db_block] getInsts] {
  if {[[$inst getMaster] getName] ne "WELLTAP"} { continue }
  set box [$inst getBBox]
  if {[$box xMax] > $blockX1 && [$box yMin] < $blockY2} {
    odb::dbInst_destroy $inst
  }
}

cut_rows -halo_width_x $sramHaloX -halo_width_y $sramHaloY
global_connect

# Save an image before PDN insertion. PDN channel-repair failures are easier to
# debug from the pure floorplan with rows already cut around fixed macros.
report_image "01-04_${proj_name}.pre_pdn" true


utl::report "###############################################################################"
utl::report "# 01-05: Power Grid"
utl::report "###############################################################################"
source scripts/power_grid.tcl

# Save checkpoint
save_checkpoint 01_${proj_name}.floorplan
report_image "01_${proj_name}.floorplan" true

utl::report "###############################################################################"
utl::report "# Stage 01 complete: Checkpoint saved to ${save_dir}/01_${proj_name}.floorplan.zip"
utl::report "###############################################################################"
