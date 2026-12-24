from app.queue import drop_finished


def test_removes_neighbouring_finished_jobs_in_place():
    jobs = [{"id": 1, "state": "finished"}, {"id": 2, "state": "finished"}, {"id": 3, "state": "pending"}]
    drop_finished(jobs)
    assert [job["id"] for job in jobs] == [3]


def test_leaves_an_empty_list_alone():
    jobs = []
    drop_finished(jobs)
    assert jobs == []
