import os


class FileLock:
    def __init__(self, path):
        self.path = path

    def acquire(self):
        try:
            os.close(os.open(self.path, os.O_CREAT | os.O_EXCL))
            return True
        except FileExistsError:
            return False

    def release(self):
        os.unlink(self.path)
