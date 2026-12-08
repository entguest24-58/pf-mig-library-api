import { randomBytes } from "crypto";
import { NextFunction, Request, Response } from "express";
import { hashPassword, User, users } from "./db";

const sessions = new Map<string, number>();

export interface AuthedRequest extends Request {
  user?: User;
}

export function login(email: string, password: string): string | null {
  const user = users.find((u) => u.email === email.toLowerCase());
  if (!user || user.passwordHash !== hashPassword(password)) return null;
  const token = randomBytes(24).toString("hex");
  sessions.set(token, user.id);
  return token;
}

export function requireAuth(req: AuthedRequest, res: Response, next: NextFunction) {
  const header = req.header("authorization") || "";
  const token = header.startsWith("Bearer ") ? header.slice(7) : "";
  const userId = sessions.get(token);
  const user = users.find((u) => u.id === userId);
  if (!user) return res.status(401).json({ error: "sign in required" });
  req.user = user;
  next();
}

export function requireAdmin(req: AuthedRequest, res: Response, next: NextFunction) {
  if (req.user?.role !== "admin") return res.status(403).json({ error: "admins only" });
  next();
}
