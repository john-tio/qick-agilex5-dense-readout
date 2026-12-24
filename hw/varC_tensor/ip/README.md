# Native AI Tensor IP (`native_tensor_fxp`)

Generated and wired into varC:

```bat
ip-deploy --component-name=agilex_native_tensor_dsp --output-name=native_tensor_fxp ...
qsys-generate native_tensor_fxp.ip --synthesis=VERILOG --family="Agilex 5" --part=A5ED065BB32AE4S
```

- Mode: `TENSOR_FXP`
- Project: `IP_FILE` + `USE_NATIVE_TENSOR_IP=1` in `qick_varC.qsf`
- Fitter check: look for `Tensor Fixed-Point` count in `*.fit.rpt`
