# Production image for the Irbid pilot of FixMyStreet.
# Build from the top of the checkout (with the commonlib submodule):
#   docker compose -f docker/irbid/compose.yml build
FROM ubuntu:24.04

ARG DEBIAN_FRONTEND=noninteractive
RUN apt-get update -qq \
 && apt-get install -qq -y --no-install-recommends \
      ca-certificates curl git make g++ perl cron rsync python3 gettext \
      jhead liblocale-gettext-perl libpng-dev perlmagick libmath-bigint-gmp-perl \
      libexpat1-dev libssl-dev zlib1g-dev libxml2-dev libreadline-dev libpq-dev \
      postgresql-client locales tzdata \
 && sed -i -e 's/^# *\(en_GB.UTF-8\)/\1/' -e 's/^# *\(ar_JO.UTF-8\)/\1/' /etc/locale.gen \
 && locale-gen \
 && rm -rf /var/lib/apt/lists/*

ENV LANG=en_GB.UTF-8 TZ=Asia/Amman
RUN useradd --create-home --shell /bin/bash fms
WORKDIR /var/www/fixmystreet

# Perl modules first, so this slow step is cached until cpanfile changes.
RUN chown fms:fms /var/www/fixmystreet
USER fms
COPY --chown=fms:fms cpanfile cpanfile.snapshot ./
COPY --chown=fms:fms vendor ./vendor
RUN vendor/bin/carton install --deployment --without uk --without zurich \
 && rm -rf /home/fms/.cpanm local/cache

# The site: CSS, translations
COPY --chown=fms:fms . .
RUN cp conf/general.yml-irbid conf/general.yml \
 && bin/make_css \
 && commonlib/bin/gettext-makemo FixMyStreet \
 && bin/irbid/make-po \
 && rm conf/general.yml

# The entrypoint starts as root to write the configuration, then runs
# everything as fms.
USER root
RUN cp -a web /opt/fms-web \
 && ln -sf /usr/share/zoneinfo/Asia/Amman /etc/localtime && echo Asia/Amman > /etc/timezone \
 && mkdir -p /var/www/data && chown fms:fms /var/www/data

EXPOSE 3000
ENTRYPOINT ["docker/irbid/entrypoint.sh"]
CMD ["web"]
