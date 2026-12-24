# Placeholder writer for Native AI Tensor IP bring-up notes.
# qsys-script may not support "file normalize" in all builds — keep this simple.

set outdir [file join [file dirname [info script]] .. hw varC_tensor ip]
file mkdir $outdir

set readme [file join $outdir README.md]
puts "IP output directory: $outdir"
puts "See $readme for GUI generation steps (Native AI Optimized DSP, TENSOR_FXP)."
puts "Catalog name: agilex_native_tensor_dsp"
