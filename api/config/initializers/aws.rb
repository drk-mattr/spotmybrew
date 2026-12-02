# Las fotos van a R2 con credenciales explícitas: el SDK de AWS nunca debe buscar un instance profile
# (IMDS) de EC2. Sin esto, si faltan las llaves tarda ~2 s en cada intento antes de fallar.
ENV["AWS_EC2_METADATA_DISABLED"] ||= "true"
