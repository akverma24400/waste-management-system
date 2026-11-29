# Stage 1: Install production dependencies
FROM node:22-alpine AS dependencies

WORKDIR /app

COPY package*.json ./

RUN npm ci --omit=dev


# Stage 2: Production image

FROM node:22-alpine AS production
WORKDIR /app
ENV NODE_ENV=production

# Copy installed dependencies
COPY --from=dependencies /app/node_modules ./node_modules

# Copy application files
COPY package*.json ./
COPY backend ./backend
COPY frontend ./frontend
USER node
EXPOSE 3000

CMD ["node", "backend/server.js"]