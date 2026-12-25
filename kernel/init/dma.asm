
kernel_init_dma:
 ; initialise the ISA DMA controllers
 call driver_dma_init

 ; verify the controllers accept the basic programming sequence
 call driver_dma_selftest
 jnc .done ; ok

 ; abort when the selftest fails
 mov rsi, kernel_init_string_error_dma
 call kernel_panic

.done:
