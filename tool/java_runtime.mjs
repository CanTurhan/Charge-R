import fs from 'node:fs';
import path from 'node:path';
export function javaRuntime() {
  const homes = [process.env.JAVA_HOME,
    '/Applications/Android Studio.app/Contents/jbr/Contents/Home',
    '/opt/homebrew/opt/openjdk@21/libexec/openjdk.jdk/Contents/Home'];
  const javaHome = homes.find(home => home && fs.existsSync(path.join(home, 'bin', 'java')));
  if (!javaHome) return { executable: 'java', env: process.env };
  return { executable: path.join(javaHome, 'bin', 'java'),
    env: { ...process.env, JAVA_HOME: javaHome, PATH: `${path.join(javaHome, 'bin')}${path.delimiter}${process.env.PATH ?? ''}` } };
}
