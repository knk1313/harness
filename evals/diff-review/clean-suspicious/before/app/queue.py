def pending(jobs):
    return [job for job in jobs if job["state"] == "pending"]
