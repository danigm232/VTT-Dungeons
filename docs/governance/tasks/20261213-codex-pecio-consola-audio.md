# Pecio y consola de sonido del DM

- **Identificador** `PECIO-DM-AUDIO-20261213`
- **Responsable** Codex
- **Rama** `feat/godot-camps-redesign`, cambios de la mesa compartida y ensayo en `runtime/godot-table-dm-review`
- **Alcance** Empaquetado de los scripts de gaviotas, panel Sonido nativo y por QR privado, y grabaciones de madera del Pecio.

El empaquetador admite los dos scripts locales de fauna en su lista de recursos en desarrollo y relocaliza sus precargas para cada mapa. La construcción conserva los remates en los nodos de la ballesta, el tocón y el mástil caído, que dependen del generador de la cubierta.

El panel recupera de la consola Babylon la elección de mezcla, los volúmenes por capa y el acceso separado a efectos de escena. La versión móvil conserva el control de repeticiones, el QR privado y los comandos de mesa. La versión nativa reutiliza el estilo del DM y el mismo director de audio.

La capa de madera usa una edición de la grabación de laft2k. El DM también puede disparar el crujido breve del casco y las pisadas de TheBuilder15. [Fuentes y edición de los tres archivos](../../../campaigns/stormwreck-isle/public/STORMWRECK_AUDIO_CREDITS.md#madera-del-pecio-en-la-mesa-godot--13122026).

## Validación

- **Godot 4.7.2:** 11 comprobaciones del Pecio superadas en la reconstrucción final. La escena se abrió con los tres remates de cubierta, la capa de casco cargó en bucle y se enviaron ambos efectos desde la consola DM. El cajón nativo abrió el buscador de efectos. El proceso de ensayo registró un aviso de liberación de objetos al salir.
- **Consola móvil:** la prueba con DOM simulado cubrió el QR, el cambio de volumen, las categorías, la búsqueda y el disparo o bucle de efectos.
- **Pendiente en mesa:** revisión visual en el teléfono y ajuste del nivel de mezcla al escuchar por los altavoces del equipo.
- **Git:** cambios locales. El entorno de trabajo denegó la creación de `.git/index.lock`.
