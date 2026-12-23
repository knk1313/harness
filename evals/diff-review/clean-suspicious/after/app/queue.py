def pending(jobs):
    return [job for job in jobs if job["state"] == "pending"]


def drop_finished(jobs):
    for index in range(len(jobs) - 1, -1, -1):
        if jobs[index]["state"] == "finished":
            del jobs[index]
