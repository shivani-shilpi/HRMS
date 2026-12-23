# syntax=docker/dockerfile:1
# check=error=true

# Make sure RUBY_VERSION matches the Ruby version in .ruby-version
ARG RUBY_VERSION=3.2.3
FROM docker.io/library/ruby:$RUBY_VERSION AS base

# Rails app lives here
WORKDIR /rails

# Install the Bundler version from the lockfile, from a local file (no download)
# COPY vendor/bundler/bundler-2.6.8.gem /tmp/bundler-2.6.8.gem
# RUN gem install --local /tmp/bundler-2.6.8.gem && rm /tmp/bundler-2.6.8.gem

# Install the Bundler version from the lockfile
RUN gem install bundler -v 2.6.8

# Set production environment
ENV RAILS_ENV="production" \
    BUNDLE_DEPLOYMENT="1" \
    BUNDLE_PATH="/usr/local/bundle" \
    BUNDLE_WITHOUT="development:test"

# Throw-away build stage to reduce size of final image
FROM base AS build

# Install application gems from the local cache (never contacts rubygems.org)
# COPY Gemfile Gemfile.lock ./
# COPY vendor/cache vendor/cache
# RUN bundle install --local && \
# Install application gems
COPY Gemfile Gemfile.lock ./
RUN bundle install && \
    rm -rf ~/.bundle/ "${BUNDLE_PATH}"/ruby/*/cache "${BUNDLE_PATH}"/ruby/*/bundler/gems/*/.git && \
    bundle exec bootsnap precompile --gemfile

# Copy application code
COPY . .

# Make sure the scripts are executable
RUN chmod +x bin/*

# Precompile bootsnap code for faster boot times
RUN bundle exec bootsnap precompile app/ lib/

# Precompile assets without requiring RAILS_MASTER_KEY
RUN SECRET_KEY_BASE_DUMMY=1 ./bin/rails assets:precompile

# Remove the gem cache so it doesn't ship in the final image
RUN rm -rf vendor/cache vendor/bundler

# Final stage for app image
FROM base

# Copy built artifacts: gems, application
COPY --from=build "${BUNDLE_PATH}" "${BUNDLE_PATH}"
COPY --from=build /rails /rails

# Run as a non-root